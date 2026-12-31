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
  'phrase:10': 'phrase:line_10',
  'throw:7': 'throw:u2615',
  'emoji:9': 'emoji:u1f60e',
  'phrase:11': 'phrase:line_11',
  'throw:8': 'throw:u1f9fd',
  'emoji:10': 'emoji:u1f914',
  'phrase:12': 'phrase:line_12',
  'throw:9': 'throw:u1f36b',
  'emoji:11': 'emoji:u1f607',
  'phrase:13': 'phrase:line_13',
  'throw:10': 'throw:u1f34c',
  'emoji:12': 'emoji:u1f643',
  'phrase:14': 'phrase:line_14',
  'throw:11': 'throw:u1f33b',
  'emoji:13': 'emoji:u1f92b',
  'phrase:15': 'phrase:line_15',
  'throw:12': 'throw:u1f954',
  'emoji:14': 'emoji:u1f60f',
  'phrase:16': 'phrase:line_16',
  'throw:13': 'throw:u1f340',
  'emoji:15': 'emoji:u1f973',
  'phrase:17': 'phrase:line_17',
  'throw:14': 'throw:u1f9c5',
  'emoji:16': 'emoji:u1f62c',
  'phrase:18': 'phrase:line_18',
  'throw:15': 'throw:u1f369',
  'emoji:17': 'emoji:u1f9d0',
  'phrase:19': 'phrase:line_19',
  'throw:16': 'throw:u1f34b',
  'emoji:18': 'emoji:u1f92f',
  'phrase:20': 'phrase:line_20',
  'throw:17': 'throw:u1f388',
  'emoji:19': 'emoji:u1f634',
  'phrase:21': 'phrase:line_21',
  'throw:18': 'throw:u1fa74',
  'emoji:20': 'emoji:u1f631',
  'phrase:22': 'phrase:line_22',
  'throw:19': 'throw:u1f353',
  'emoji:21': 'emoji:u1f92d',
  'phrase:23': 'phrase:line_23',
  'throw:20': 'throw:u1f9e6',
  'emoji:22': 'emoji:u1f624',
  'phrase:24': 'phrase:line_24',
  'throw:21': 'throw:u1f379',
  'emoji:23': 'emoji:u1f929',
  'phrase:25': 'phrase:line_25',
  'throw:22': 'throw:u1f336',
  'emoji:24': 'emoji:u1f910',
  'phrase:26': 'phrase:line_26',
  'throw:23': 'throw:u1f490',
  'emoji:25': 'emoji:u1f635',
  'phrase:27': 'phrase:line_27',
  'throw:24': 'throw:u1f9fb',
  'emoji:26': 'emoji:u1f97a',
  'phrase:28': 'phrase:line_28',
  'throw:25': 'throw:u1f9f8',
  'emoji:27': 'emoji:u1f925',
  'phrase:29': 'phrase:line_29',
  'throw:26': 'throw:u1f96c',
  'emoji:28': 'emoji:u1f913',
  'phrase:30': 'phrase:line_30',
  'throw:27': 'throw:u1f381',
  'emoji:29': 'emoji:u1f608',
  'phrase:31': 'phrase:line_31',
  'throw:28': 'throw:u1f967',
  'emoji:30': 'emoji:u1f920',
  'phrase:32': 'phrase:line_32',
  'throw:29': 'throw:u1f942',
  'emoji:31': 'emoji:u1f633',
  'phrase:33': 'phrase:line_33',
  'throw:30': 'throw:u1f41f',
  'emoji:32': 'emoji:u1f976',
  'phrase:34': 'phrase:line_34',
  'throw:31': 'throw:u1f48e',
  'emoji:33': 'emoji:u1f921',
  'phrase:35': 'phrase:line_35',
  'throw:32': 'throw:u1f9ca',
  'emoji:34': 'emoji:u1f62e',
  'phrase:36': 'phrase:line_36',
  'throw:33': 'throw:u1f3c6',
  'emoji:35': 'emoji:u1fae3',
  'phrase:37': 'phrase:line_37',
  'throw:34': 'throw:u1f349',
  'emoji:36': 'emoji:u1f917',
  'phrase:38': 'phrase:line_38',
  'throw:35': 'throw:u1f396',
  'emoji:37': 'emoji:u1fae1',
  'phrase:39': 'phrase:line_39',
  'throw:36': 'throw:u1f9a8',
  'emoji:38': 'emoji:u1f63c',
  'phrase:40': 'phrase:line_40',
  'emoji:39': 'emoji:u1f911',
  'emoji:40': 'emoji:u1f978',
  'phrase:41': 'phrase:line_41',
  'throw:37': 'throw:u1f4a3',
  'throw:38': 'throw:u1f451',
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
