// Private Glicko-2. One completed table is one period, one comparison per human opponent.
interface Skill { rating: number; rd: number; sigma: number; }
interface SkillGame { rating: number; rd: number; score: number; }
interface ProgressPlayer { id: string; name: string; avatar: number; comparisons?: SkillGame[]; }
var SKILL_KEY = 'match_skill';

function initialSkill(): Skill {
  return {rating: SKILL.initial, rd: SKILL.deviation, sigma: SKILL.volatility};
}

function readSkills(nk: nkruntime.Nakama, ids: string[]): {[id: string]: Skill} {
  var result: {[id: string]: Skill} = {};
  var rows = nk.storageRead(ids.map(function (userId) { return {collection: COLLECTION, key: SKILL_KEY, userId: userId}; }));
  rows.forEach(function (row) { result[row.userId] = row.value as Skill; });
  return result;
}

function nextSkill(self: Skill, games: SkillGame[]): Skill {
  if (!games.length) return self;
  var scale = 173.7178;
  var phi = self.rd / scale;
  var precision = 0, residual = 0;
  games.forEach(function (game) {
    var g = 1 / Math.sqrt(1 + 3 * Math.pow(game.rd / (scale * Math.PI), 2));
    var expected = 1 / (1 + Math.exp(g * (game.rating - self.rating) / scale));
    precision += g * g * expected * (1 - expected);
    residual += g * (game.score - expected);
  });
  var variance = 1 / Math.max(precision, 1e-12);
  var delta = variance * residual;
  var a = Math.log(self.sigma * self.sigma);
  // Solve the Glicko-2 volatility equation in log space by bounded bisection.
  function f(x: number): number {
    var e = Math.exp(x), sum = phi * phi + variance + e;
    return e * (delta * delta - sum) / (2 * sum * sum) - (x - a) / (SKILL.tau * SKILL.tau);
  }
  var lo = a - SKILL.tau, hi = a + SKILL.tau;
  while (hi < 60 && f(hi) > 0) hi += SKILL.tau;
  for (var i = 0; i < 40; i++) {
    var mid = (lo + hi) / 2;
    if (f(mid) > 0) lo = mid; else hi = mid;
  }
  var sigma = Math.exp((lo + hi) / 4);
  var weight = 1 / (1 / (phi * phi + sigma * sigma) + precision);
  return {rating: self.rating + scale * weight * residual, rd: scale * Math.sqrt(weight), sigma: sigma};
}

function skillWrite(nk: nkruntime.Nakama, user: string, games: SkillGame[]): nkruntime.StorageWriteRequest {
  var obj = readObject(nk, user, SKILL_KEY);
  return contractWrite(user, COLLECTION, SKILL_KEY, nextSkill(obj ? obj.value : initialSkill(), games), obj ? obj.version : '*');
}

function compareSeats(state: TableState, placements: number[][]): void {
  if (!state.skills) return;
  var ranks: number[] = [];
  placements.forEach(function (group, rank) { group.forEach(function (seat) { ranks[seat] = rank; }); });
  state.seats.forEach(function (seat, i) {
    if (!seat.human) return;
    var comparisons: SkillGame[] = [];
    state.seats.forEach(function (other, j) {
      if (i === j || !other.human) return;
      var opponent = state.skills![other.id] || initialSkill();
      var mine = seat.forfeit ? state.size : ranks[i];
      var theirs = other.forfeit ? state.size : ranks[j];
      comparisons.push({rating: opponent.rating, rd: opponent.rd, score: mine === theirs ? 0.5 : mine < theirs ? 1 : 0});
    });
    seat.comparisons = comparisons;
  });
}

function searchBand(state: TableState): number {
  if (!state.searchDeadline) return 0;
  var elapsed = 1 - (state.searchDeadline - state.tick) / secTicks(state.cfg.searchSec);
  var band = 0;
  for (var i = 1; i < SKILL.bands.length; i++) if (elapsed + 1e-9 >= SKILL.bands[i].from) band = i;
  return band;
}

interface OpenTable { id: string; users: string[]; band: number; }

// Soft preference only. Never open another table to avoid a skill difference.
function chooseTable(nk: nkruntime.Nakama, logger: nkruntime.Logger, user: string, tables: OpenTable[]): string {
  if (!tables.length) return '';
  if (tables.length === 1) return tables[0].id;
  var ids = [user];
  tables.forEach(function (t) { ids = ids.concat(t.users); });
  var skills: {[id: string]: Skill} = {};
  try { skills = readSkills(nk, ids); }
  catch (e) { logger.warn('skill lookup failed: %s', e); }
  var mine = (skills[user] || initialSkill()).rating;
  function gap(t: OpenTable): number {
    var total = 0;
    t.users.forEach(function (id) { total += Math.abs((skills[id] || initialSkill()).rating - mine); });
    return total / Math.max(1, t.users.length);
  }
  tables.sort(function (a, b) {
    if (!a.users.length || !b.users.length) return b.users.length - a.users.length;
    var x = gap(a), y = gap(b);
    var ax = Math.max(0, x - SKILL.bands[a.band].gap);
    var by = Math.max(0, y - SKILL.bands[b.band].gap);
    return ax - by || b.band - a.band || b.users.length - a.users.length || x - y || (a.id < b.id ? -1 : a.id === b.id ? 0 : 1);
  });
  return tables[0].id;
}
