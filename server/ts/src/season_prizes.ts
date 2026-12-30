// Season prizes. The result, wallet change and optional temporary title share a single transaction.
var KING_TITLE = 'season_king';
var SEASON_TICKETS = 'season_tickets';
interface PrizeCandidate { id: string; points: number; reached: number; }

function prizeTournament(state: TableState, s: Seat): boolean {
  return state.kind === 'public' && state.mode === 'series' && state.fee > 0 && s.human && !s.forfeit;
}

// Called inside the versioned game-id journal write. A retry cannot add another tournament.
function countTournament(writes: nkruntime.StorageWriteRequest[], form: any, id: string, ended: number, points: number): void {
  var season = seasonAt(ended);
  if (season.number < PROGRESS.prizeFirstSeason || Date.now() >= season.endsAt + PROGRESS.prizeGraceMs) return;
  var qualified = form.paid >= PROGRESS.prizeMinTournaments && form.points > 0;
  form.paid = (form.paid || 0) + 1;
  form.points = (form.points || 0) + points;
  if (points) form.reached = Math.max(form.reached || 0, ended);
  writes.push({collection: COLLECTION, key: 'season_summary_' + season.number, userId: id,
    value: {season: season.number, paid: form.paid, points: form.points}, permissionRead: 0, permissionWrite: 0});
  if (form.paid < PROGRESS.prizeMinTournaments || !form.points || (qualified && !points)) return;
  writes.push({collection: 'season_field_' + season.number, key: 'score', userId: id,
    value: {points: form.points, reached: form.reached}, permissionRead: 0, permissionWrite: 0});
  if (!qualified) writes.push({collection: SEASON_TICKETS, userId: id, key: String(season.number),
    value: {due: season.endsAt + PROGRESS.prizeGraceMs}, version: '*', permissionRead: 0, permissionWrite: 0});
}

function prizeField(nk: nkruntime.Nakama, number: number, freeze: boolean): PrizeCandidate[] {
  var key = 'season_final_' + number;
  var saved = freeze && readObject(nk, SYSTEM_USER, key);
  if (saved) return saved.value.rows;
  var rows: PrizeCandidate[] = [], cursor = '';
  do {
    var page = nk.storageList(undefined, 'season_field_' + number, 100, cursor);
    (page.objects || []).forEach(function (obj) {
      rows.push({id: obj.userId, points: obj.value.points, reached: obj.value.reached});
    });
    cursor = page.cursor || '';
  } while (cursor);
  rows.sort(function (a, b) {
    return b.points - a.points || a.reached - b.reached || (a.id < b.id ? -1 : a.id === b.id ? 0 : 1);
  });
  if (freeze) {
    try {
      nk.storageWrite([{collection: COLLECTION, userId: SYSTEM_USER, key: key, value: {rows: rows},
        version: '*', permissionRead: 0, permissionWrite: 0}]);
    } catch (e) {
      var winner = readObject(nk, SYSTEM_USER, key);
      if (!winner) throw e;
      return winner.value.rows;
    }
  }
  return rows;
}

function seasonStanding(rows: PrizeCandidate[], id: string, number: number): any {
  var i = 0;
  while (i < rows.length && rows[i].id !== id) i++;
  if (i === rows.length) return null;
  var first = i;
  while (first > 0 && rows[first - 1].points === rows[i].points) first--;
  var result = {season: number, rank: i + 1, total: rows.length, top: 0, chips: 0, king: i === 0, need: 0, target: 0};
  for (var j = 0; j < PROGRESS.prizeTiers.length; j++) {
    var tier = PROGRESS.prizeTiers[j];
    var count = Math.floor(tier.top * rows.length / 100);
    if (first < count) {
      result.top = tier.top;
      result.chips = tier.chips;
      break;
    }
    if (count > 0) {
      result.target = tier.top;
      result.need = rows[count - 1].points - rows[i].points;
    }
  }
  return result;
}

// Keep the private game journal out of history reads and never issue prizes from a view.
function seasonHistory(nk: nkruntime.Nakama, id: string, current: number): any[] {
  var requests: nkruntime.StorageReadRequest[] = [];
  for (var n = current - 1; n >= Math.max(PROGRESS.prizeFirstSeason, current - 12); n--) {
    requests.push({collection: COLLECTION, key: 'season_summary_' + n, userId: id},
      {collection: COLLECTION, key: 'season_paid_' + n, userId: id});
  }
  if (!requests.length) return [];
  var fields: {[key: string]: any} = {};
  nk.storageRead(requests).forEach(function (o) { fields[o.key] = o.value; });
  var rows: any[] = [];
  for (var i = 0; i < requests.length; i += 2) {
    var summary = fields[requests[i].key], paid = fields[requests[i+1].key];
    if (!summary && !paid) continue;
    rows.push({season: (summary || paid).season, games: summary ? summary.paid : 0,
      points: summary ? summary.points : 0, rank: paid ? paid.rank : 0, total: paid ? paid.total : 0,
      top: paid ? paid.top : 0, chips: paid ? paid.chips : 0, king: !!(paid && paid.king),
      pending: !paid && summary.paid >= PROGRESS.prizeMinTournaments && summary.points > 0});
  }
  return rows;
}

function seasonForecast(nk: nkruntime.Nakama, id: string, season: Season): any {
  var form = readObject(nk, id, 'form_s' + season.number);
  var paid = form ? form.value.paid || 0 : 0;
  var qualified = paid >= PROGRESS.prizeMinTournaments && form && form.value.points > 0;
  return {history: seasonHistory(nk, id, season.number), season: season.number, starts: PROGRESS.prizeFirstSeason, paid: paid, required: PROGRESS.prizeMinTournaments,
    tiers: PROGRESS.prizeTiers, standing: qualified ? seasonStanding(prizeField(nk, season.number, false), id, season.number) : null};
}

function ownsSeasonTitle(nk: nkruntime.Nakama, id: string): boolean {
  var previous = seasonAt(Date.now()).number - 1;
  if (previous < PROGRESS.prizeFirstSeason) return false;
  var receipt = readObject(nk, id, 'season_paid_' + previous);
  return !!receipt && receipt.value.king === true;
}

function commitSeason(nk: nkruntime.Nakama, logger: nkruntime.Logger, id: string, key: string, result: any, dev: boolean): void {
  var chips: {[key: string]: number} = {};
  chips[WALLET_KEY] = result.chips;
  nk.multiUpdate([], [{collection: COLLECTION, key: key, userId: id, version: '*',
    permissionRead: 0, permissionWrite: 0, value: result}], [], result.chips ? [{userId: id,
    changeset: chips, metadata: {reason: dev ? 'dev_season' : 'season_prize', season: result.season}}] : [], true);
  if (result.chips) {
    try { writeChipsRecord(nk, id, chipsOf(nk, id)); }
    catch (e) { logger.warn('season balance board delayed user=%s error=%s', id, String(e)); }
  }
}

// Issue at most one envelope per login. The ticket is removed only when the client acknowledges it.
function settleSeason(nk: nkruntime.Nakama, logger: nkruntime.Logger, id: string): any {
  var now = Date.now();
  if (seasonAt(now).number <= PROGRESS.prizeFirstSeason) return null;
  try {
    var tickets = nk.storageList(id, SEASON_TICKETS, 100, '').objects || [];
    tickets.sort(function (a, b) { return Number(a.key) - Number(b.key); });
    for (var i = 0; i < tickets.length; i++) {
      var t = tickets[i], number = Number(t.key);
      if (now < t.value.due || number >= seasonAt(now).number) continue;
      var key = 'season_paid_' + number;
      var saved = readObject(nk, id, key);
      if (saved) return saved.value;
      var result = seasonStanding(prizeField(nk, number, true), id, number);
      if (!result) throw new Error('season entrant missing');
      commitSeason(nk, logger, id, key, result, false);
      return result;
    }
  } catch (e) {
    logger.warn('season settlement deferred user=%s error=%s', id, String(e));
  }
  return null;
}

var rpcSeasonSeen: nkruntime.RpcFunction = function (ctx, logger, nk, payload) {
  var number = Number(parse(payload).season);
  var id = ctx.userId as string;
  if (!readObject(nk, id, 'season_paid_' + number)) return fail('unknown_season');
  nk.storageDelete([{collection: SEASON_TICKETS, key: String(number), userId: id}]);
  return ok({});
};
