// Prizes of levels by their kinds. The catalogue LEVEL_REWARDS (config.ts) says what a level gives: any number of
// prizes of any kinds. A kind behaves in one of two ways:
//   · permanent item (title, phrase, emoji, throw, any kind not named here): owned forever, kept by its key
//     `kind:id` in LEVEL_ITEMS_KEY (leaders.ts, grantRewards). What may be put on has a slot of its own with its
//     own check (a title: bc_set_title); a reaction has none and works as soon as it is owned.
//   · counted prize (an `amount` in the catalogue): paid once by the server through COUNTED_REWARDS, never kept
//     among the items. The payment and its mark `kind:id` in LEVEL_GRANTS_KEY are one write.

/** Counted kinds → what `amount` of them changes in the wallet. A new one (tickets, packs) needs an entry here. */
var COUNTED_REWARDS: {[kind: string]: (amount: number) => number} = {
  chips: function (amount) { return amount; },
};

/** Reactions everybody has: ids 0..n-1 of the protocol (concept/reactions.md). */
var FREE_REACTIONS: {[kind: string]: number} = {emoji: 8, phrase: 8, 'throw': 5};
/** Reactions that are prizes: `kind:number` of the protocol → the reward that opens it. Numbers are never reused
 *  nor moved: clients of every version draw by them. */
var REWARD_REACTIONS: {[reaction: string]: string} = {
  'phrase:8': 'phrase:your_move',
  'emoji:8': 'emoji:wink',
  'throw:5': 'throw:cake',
  'throw:6': 'throw:star',
  'phrase:9': 'phrase:bravo',
};

function hasOwn(map: {[key: string]: any}, key: string): boolean {
  return Object.prototype.hasOwnProperty.call(map, key);
}

/** The reward that opens this reaction: '' = free for everybody, null = no such reaction. */
function reactionReward(kind: string, id: number): string | null {
  if (!hasOwn(FREE_REACTIONS, kind) || typeof id !== 'number' || id % 1 !== 0 || id < 0) return null;
  if (id < FREE_REACTIONS[kind]) return '';
  var key = kind + ':' + id;
  return hasOwn(REWARD_REACTIONS, key) ? REWARD_REACTIONS[key] : null;
}

function isCounted(item: LevelReward): boolean {
  return item.amount !== undefined || hasOwn(COUNTED_REWARDS, item.kind);
}

/** A counted prize that was paid. `level` and `amount` are those of the payment. */
interface LevelGrant extends LevelReward {
  amount: number;
}

/** Paid counted prizes of a player and which of them no client has shown yet. */
interface GrantsBox {
  paid: LevelGrant[];
  unseen: string[];
}

function grantsBox(value: any): GrantsBox {
  var v = value || {};
  return {paid: (v.paid || []).slice(), unseen: (v.unseen || []).slice()};
}

/** Pays the counted prizes of the levels passed that were not paid yet: chips and marks together or not at all,
 *  so a repeat, a second device or a lost answer never pays twice. null = not readable now. */
function grantCounted(nk: nkruntime.Nakama, logger: nkruntime.Logger, userId: string, level: number): GrantsBox | null {
  for (var attempt = 0; attempt < PROGRESS.writeAttempts; attempt++) {
    try {
      var obj = readObject(nk, userId, LEVEL_GRANTS_KEY);
      var box = grantsBox(obj && obj.value);
      var known: {[key: string]: boolean} = {};
      box.paid.forEach(function (item) { known[rewardKey(item)] = true; });
      var chips = 0;
      var added = 0;
      LEVEL_REWARDS.forEach(function (item) {
        var key = rewardKey(item);
        var amount = Number(item.amount);
        if (!isCounted(item) || known[key] || !item.id || item.level < 1 || item.level > level || item.level % 1 !== 0) return;
        if (!hasOwn(COUNTED_REWARDS, item.kind) || !(amount > 0) || amount % 1 !== 0) {
          logger.error('progress grant_unknown kind=%s id=%s', item.kind, item.id); // Waits for a server that can pay it.
          return;
        }
        known[key] = true;
        chips += COUNTED_REWARDS[item.kind](amount);
        added++;
        box.paid.push({level: item.level, kind: item.kind, id: item.id, amount: amount});
        box.unseen.push(key);
      });
      if (added > 0) {
        commitContracts(nk, logger, userId, [{collection: COLLECTION, key: LEVEL_GRANTS_KEY, userId: userId, value: box,
          version: obj ? obj.version : '*', permissionRead: 1, permissionWrite: 0}], chips, {reason: 'level_reward'});
        logger.info('progress grants_paid user=%s count=%d chips=%d', userId, added, chips);
      }
      return box;
    } catch (e) {
      if (attempt + 1 === PROGRESS.writeAttempts) logger.error('progress grants_failed user=%s error=%s', userId, String(e));
    }
  }
  return null;
}

/** Counted prizes that were on the player's screen (as markRewardsSeen). null = not saved. */
function markGrantsSeen(nk: nkruntime.Nakama, logger: nkruntime.Logger, userId: string, keys: string[]): string[] | null {
  for (var attempt = 0; attempt < PROGRESS.writeAttempts; attempt++) {
    try {
      var obj = readObject(nk, userId, LEVEL_GRANTS_KEY);
      if (!obj) return [];
      var box = grantsBox(obj.value);
      var left = box.unseen.filter(function (key) { return keys.indexOf(key) < 0; });
      if (left.length === box.unseen.length) return left;
      box.unseen = left;
      writeObject(nk, userId, LEVEL_GRANTS_KEY, box, obj.version);
      return left;
    } catch (e) {
      if (attempt + 1 === PROGRESS.writeAttempts) logger.error('progress grants_seen_failed user=%s error=%s', userId, String(e));
    }
  }
  return null;
}

/** Keys of the reactions among these items: what the table lets their owner send. */
function ownedReactions(items: LevelReward[]): string[] {
  return items.filter(function (item) { return hasOwn(FREE_REACTIONS, item.kind); }).map(rewardKey);
}
