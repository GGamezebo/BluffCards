// Free calendar pass. The write is part of the same transaction as the game or contract receipt.
var PASS_KEY = 'club_pass';
var PASS_STEPS = [
  {need: 2, key: 'phrase:bravo'}, {need: 5, key: 'back:deco'},
  {need: 9, key: 'cloth:blue'}, {need: 14, key: 'throw:star'},
  {need: 20, key: 'effect:gold'}, {need: 27, key: 'back:casino'},
  {need: 35, key: 'cloth:wine'}, {need: 45, key: 'avatar:magician'},
];

interface ClubPass {
  scores: {[season:string]:number};
  owned: string[];
  equipped: {[slot:string]:string};
}

function passState(value: any): ClubPass {
  var v = value || {};
  return JSON.parse(JSON.stringify({scores:v.scores || {}, owned:v.owned || [], equipped:v.equipped || {}}));
}

function passFor(nk: nkruntime.Nakama, user: string): ClubPass {
  var obj = readObject(nk,user,PASS_KEY);
  return passState(obj && obj.value);
}

function passReactions(nk: nkruntime.Nakama, user: string): string[] {
  return passFor(nk,user).owned.filter(function (key) {
    return key === 'throw:star' || key === 'phrase:bravo';
  });
}

function passWrites(nk: nkruntime.Nakama, user: string, ended: number, points: number): nkruntime.StorageWriteRequest[] {
  if (points <= 0) return [];
  var obj = readObject(nk,user,PASS_KEY);
  var pass = passState(obj && obj.value);
  var season = String(seasonAt(ended).number);
  var prior = pass.scores[season] || 0;
  var score = Math.min(60, prior + points);
  if (score === prior) return [];
  pass.scores[season] = score;
  PASS_STEPS.concat([{need:60,key:'badge:'+season}]).forEach(function (step) {
    if (step.need <= score && pass.owned.indexOf(step.key) < 0) pass.owned.push(step.key);
  });
  return [contractWrite(user,COLLECTION,PASS_KEY,pass,obj ? obj.version : '*')];
}

function passView(pass: ClubPass, now: number) {
  var season = seasonAt(now);
  return {season:season.number, ends:season.endsAt, score:pass.scores[String(season.number)] || 0,
    steps:PASS_STEPS.concat([{need:60,key:'badge:'+season.number}]), owned:pass.owned, equipped:pass.equipped};
}

var rpcEquip: nkruntime.RpcFunction = function (ctx, logger, nk, payload) {
  var req = parse(payload);
  var user = ctx.userId as string;
  if (['back','cloth','effect','showcase'].indexOf(req.slot) < 0 || typeof req.key !== 'string') return fail('bad_slot');
  for (var attempt = 0; attempt < PROGRESS.writeAttempts; attempt++) {
    try {
      var obj = readObject(nk,user,PASS_KEY);
      var pass = passState(obj && obj.value);
      if (req.slot === 'showcase') {
        var keys = req.key.split(',');
        var cups = readProgress(nk,user).cups || {};
        if (keys.length > 3 || !keys.every(function (key: string, index: number) {
          if (keys.indexOf(key) !== index) return false;
          if (/^cup:(0|100|500|2500|10000|50000)$/.test(key)) return cups[key.slice(4)] > 0;
          return /^badge:[0-9]+$/.test(key) && pass.owned.indexOf(key) >= 0;
        })) return fail('locked');
      } else if (req.key && (req.key.split(':')[0] !== req.slot || pass.owned.indexOf(req.key) < 0)) return fail('locked');
      pass.equipped[req.slot] = req.key;
      nk.storageWrite([contractWrite(user,COLLECTION,PASS_KEY,pass,obj ? obj.version : '*')]);
      return ok({pass:passView(pass,Date.now())});
    } catch (_) { /* another device may have earned a prize */ }
  }
  return fail('busy');
};
