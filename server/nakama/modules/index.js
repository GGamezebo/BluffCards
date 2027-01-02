"use strict";
// Balance and timing knobs of the server (one place, no literals in handler code).
// CONFIG: fixed by the code. TUNING: defaults of the live settings (tuning.ts), which
// nakama/local.yml `runtime.env` (BC_*) and the `server_config/tuning` storage object override.
var CONFIG = {
    tickRate: 5,
    roomTimers: [20, 60, 0],
    publicSizes: [4, 6],
    defaultSeats: { quick: 4, series: 6 },
    roomSizes: [4, 6],
    minSeats: 2,
    nameMinLen: 2,
    nameMaxLen: 16,
    historySize: 40,
    maxDealRounds: 1500,
    recentSize: 20,
    gamesKept: 10,
    completedGamesCap: 2,
    momentMinPacket: 2,
    prizeRetrySec: 5,
    prizeRetrySlowAfterSec: 600,
    rematchMinLeftSec: 5,
    rematchJoinSec: 10,
    awards: {
        rules: [
            { id: 'series', coins: 3, limit: 1 },
            { id: 'fan', coins: 3, limit: 1 },
            { id: 'mask', coins: 2, limit: 1 },
            { id: 'nerves', coins: 2, limit: 1 },
            { id: 'lens', coins: 1, limit: 3 },
            { id: 'shield', coins: 5, limit: 1 },
        ],
        seriesLength: 3,
        maskPacket: 2,
        nervesPacket: 4,
        fanPile: 15,
    },
    // npm run balance:contracts: one finished game is no goal at all, two wins a day are out of reach for most.
    contracts: [
        { id: 'bluff5', tier: 0, kind: 'bluff', need: 5, min: 0 },
        { id: 'catch1', tier: 0, kind: 'catch', need: 1, min: 0 },
        { id: 'pile5', tier: 0, kind: 'pile', need: 1, min: 5 },
        { id: 'top1', tier: 0, kind: 'top', need: 1, min: 0 },
        { id: 'catch3', tier: 1, kind: 'catch', need: 3, min: 0 },
        { id: 'top2', tier: 1, kind: 'top', need: 2, min: 0 },
        { id: 'bluff10', tier: 1, kind: 'bluff', need: 10, min: 0 },
        { id: 'pile10', tier: 1, kind: 'pile', need: 1, min: 10 },
        { id: 'win1', tier: 2, kind: 'win', need: 1, min: 0 },
        { id: 'clean1', tier: 2, kind: 'clean', need: 1, min: 0 },
        { id: 'streak3', tier: 2, kind: 'streak', need: 1, min: 3 },
        { id: 'pile15', tier: 2, kind: 'pile', need: 1, min: 15 },
        { id: 'mask1', tier: 2, kind: 'mask', need: 1, min: 0 },
    ],
    contractsFirstDay: ['bluff5', 'catch3', 'win1'],
};
var TUNING = {
    searchSec: 20,
    turnSec: 20,
    turnGraceSec: 2,
    offlineTurnSec: 20,
    awaySkips: 2,
    revealSec: 2.5,
    botMinSec: 1,
    botMaxSec: 6,
    autoMinSec: 1,
    autoMaxSec: 2,
    botDelayScale: 1,
    botReactChance: 0.3,
    interludeSec: 15,
    finishedSec: 90,
    rematchSec: 15,
    emptyRoomSec: 30,
    reactGapSec: 3,
    reactWindowSec: 10,
    reactMax: 3,
    startingChips: 1000,
    awardCap: 10,
    contracts: 1,
    contractEasy: 5,
    contractMid: 10,
    contractHard: 15,
    contractChest: 10,
    // Off until accepted; a local server switches it on with BC_CLUB_GIFT=1 or bc_admin_tuning.
    clubGift: 0,
};
/** local.yml `runtime.env` names of the live settings it may preset. */
var TUNING_ENV = {
    BC_SEARCH_SEC: 'searchSec',
    BC_BOT_DELAY_SCALE: 'botDelayScale',
    BC_REVEAL_SEC: 'revealSec',
    BC_CLUB_GIFT: 'clubGift',
};
/** Seats of a public table: the requested size if allowed, the mode default if none (or 0) was sent, 0 if not allowed. */
function publicSizeFor(mode, size) {
    if (!size)
        return CONFIG.defaultSeats[mode] || CONFIG.publicSizes[0];
    var seats = Number(size);
    if (mode === 'series' && seats !== 6)
        return 0;
    return CONFIG.publicSizes.indexOf(seats) >= 0 ? seats : 0;
}
/** Bot names look like players' names: bots are not marked at public tables (concept/formats.md). */
var BOT_NAMES = ['Ира', 'Макс', 'Маша', 'Глеб', 'Лена', 'Саша', 'Ника', 'Олег', 'Яна', 'Вера',
    'Тимур', 'Аня', 'Боря', 'Зоя', 'Кирилл', 'Лиза', 'Миша', 'Нина', 'Паша', 'Рита'];
/** Avatar ids given by the server itself: to bots and to players who have not chosen a picture. */
var AVATAR_COUNT = 10;
/** Pictures a player may choose from: every cell of the portrait atlas (src/ui/components/portrait). */
var AVATAR_CHOICE = 72;
/** Levels, prestige and seasons (concept/economy.md; formulas in progress.ts). */
var PROGRESS = {
    /** Season 1 starts on 21.12.2026 00:00 Moscow time; seasons follow each other without a gap. */
    firstSeasonMs: Date.UTC(2026, 11, 20, 21),
    // Keep the announced end of season 1. From February 2027 use Moscow calendar months.
    firstSeasonEndMs: Date.UTC(2027, 0, 31, 21),
    seasonOffsetMs: 3 * 3600000,
    /** Experience: a game played to the end, places 1..3, a liar caught (counted up to the max per game). */
    xpFinish: 30,
    masteryGames: 30,
    prizeFirstSeason: 2,
    prizeMinTournaments: 10,
    prizeGraceMs: 15 * 60000,
    prizeTiers: [{ top: 1, chips: 5000 }, { top: 5, chips: 2500 }, { top: 10, chips: 1500 },
        { top: 20, chips: 800 }, { top: 35, chips: 400 }, { top: 50, chips: 200 }],
    xpPlaces: [40, 20, 10],
    xpCaught: 5,
    xpCaughtMax: 3,
    /** Level L to L+1 costs base + step * (L - 1); from `levelFlatFrom` on the cost stays the same. */
    levelBaseXp: 100,
    levelStepXp: 25,
    levelFlatFrom: 40,
    maxLevel: 100,
    /** Lifetime prestige for the last levels (91..100). */
    levelPrestige: [50, 125, 225, 350, 500, 675, 875, 1100, 1350, 1625],
    /** Prestige by place per table size, and its multiplier by entry fee (paid club only). */
    prestige: { 4: [8, 3], 6: [12, 6, 3] },
    prestigeFee: { 100: 1, 500: 1.5, 2500: 2, 10000: 2.5, 50000: 3 },
    /** Leaders screen: rows of the top; rows when the player is among them; neighbours above and below. */
    topRows: 10,
    topRowsInside: 12,
    neighbours: 2,
    writeAttempts: 5,
};
var WALLET_KEY = 'chips';
var LEADERBOARD_CHIPS = 'chips';
/** Lifetime prestige; the seasonal boards are LEADERBOARD_SEASON + season number. */
var LEADERBOARD_PRESTIGE = 'prestige_all';
var LEADERBOARD_SEASON = 'prestige_s';
/** Storage key of a player's Progress. */
var PROGRESS_KEY = 'progress';
/** Per user, key = game id: the experience of that game was given (create-only, with what it gave). Server-only. */
var PROGRESS_RECEIPTS = 'progress_receipts';
/** Per user, key = game id: a game whose experience or prestige boards are not written yet,
 *  {seat, parts, prestige, ended}; finished by settlePendingProgress. Server-only. */
var PROGRESS_PENDING = 'progress_pending';
// Permanent tiers replace one another. Only the server prices rewards.
var CLUB_TIERS = [{ level: 3, percent: 10 }, { level: 10, percent: 20 }, { level: 20, percent: 30 },
    { level: 30, percent: 40 }, { level: 50, percent: 50 }];
function clubPercent(level) {
    var percent = 0;
    CLUB_TIERS.forEach(function (tier) { if (level >= tier.level)
        percent = tier.percent; });
    return percent;
}
// Round the running total, so two 5-chip envelopes at +10% pay 11, not 12.
function clubAmount(base, percent) {
    return base + Math.round(base * percent / 100);
}
function clubPrices(values, percent) {
    var sum = 0;
    return values.map(function (value) {
        var before = clubAmount(sum, percent);
        sum += value;
        return clubAmount(sum, percent) - before;
    });
}
var LEVEL_REWARDS = [
    { level: 2, kind: 'title', id: 'guest' },
    { level: 3, kind: 'phrase', id: 'your_move' },
    { level: 5, kind: 'title', id: 'regular' },
    { level: 7, kind: 'emoji', id: 'wink' },
    { level: 10, kind: 'title', id: 'sharper' },
    { level: 10, kind: 'throw', id: 'cake' },
    { level: 15, kind: 'title', id: 'virtuoso' },
    { level: 2, kind: 'phrase', id: 'line_10' },
    { level: 4, kind: 'throw', id: 'u2615' },
    { level: 5, kind: 'emoji', id: 'u1f60e' },
    { level: 6, kind: 'phrase', id: 'line_11' },
    { level: 8, kind: 'throw', id: 'u1f9fd' },
    { level: 9, kind: 'emoji', id: 'u1f914' },
    { level: 11, kind: 'phrase', id: 'line_12' },
    { level: 12, kind: 'throw', id: 'u1f36b' },
    { level: 13, kind: 'emoji', id: 'u1f607' },
    { level: 14, kind: 'phrase', id: 'line_13' },
    { level: 15, kind: 'throw', id: 'u1f34c' },
    { level: 16, kind: 'emoji', id: 'u1f643' },
    { level: 17, kind: 'phrase', id: 'line_14' },
    { level: 18, kind: 'throw', id: 'u1f33b' },
    { level: 19, kind: 'emoji', id: 'u1f92b' },
    { level: 20, kind: 'phrase', id: 'line_15' },
    { level: 21, kind: 'throw', id: 'u1f954' },
    { level: 22, kind: 'emoji', id: 'u1f60f' },
    { level: 23, kind: 'phrase', id: 'line_16' },
    { level: 24, kind: 'throw', id: 'u1f340' },
    { level: 25, kind: 'emoji', id: 'u1f973' },
    { level: 26, kind: 'phrase', id: 'line_17' },
    { level: 27, kind: 'throw', id: 'u1f9c5' },
    { level: 28, kind: 'emoji', id: 'u1f62c' },
    { level: 29, kind: 'phrase', id: 'line_18' },
    { level: 30, kind: 'throw', id: 'u1f369' },
    { level: 31, kind: 'emoji', id: 'u1f9d0' },
    { level: 32, kind: 'phrase', id: 'line_19' },
    { level: 33, kind: 'throw', id: 'u1f34b' },
    { level: 34, kind: 'emoji', id: 'u1f92f' },
    { level: 35, kind: 'phrase', id: 'line_20' },
    { level: 36, kind: 'throw', id: 'u1f388' },
    { level: 37, kind: 'emoji', id: 'u1f634' },
    { level: 38, kind: 'phrase', id: 'line_21' },
    { level: 39, kind: 'throw', id: 'u1fa74' },
    { level: 40, kind: 'emoji', id: 'u1f631' },
    { level: 41, kind: 'phrase', id: 'line_22' },
    { level: 42, kind: 'throw', id: 'u1f353' },
    { level: 43, kind: 'emoji', id: 'u1f92d' },
    { level: 44, kind: 'phrase', id: 'line_23' },
    { level: 45, kind: 'throw', id: 'u1f9e6' },
    { level: 46, kind: 'emoji', id: 'u1f624' },
    { level: 47, kind: 'phrase', id: 'line_24' },
    { level: 48, kind: 'throw', id: 'u1f379' },
    { level: 49, kind: 'emoji', id: 'u1f929' },
    { level: 50, kind: 'phrase', id: 'line_25' },
    { level: 51, kind: 'throw', id: 'u1f336' },
    { level: 52, kind: 'emoji', id: 'u1f910' },
    { level: 53, kind: 'phrase', id: 'line_26' },
    { level: 54, kind: 'throw', id: 'u1f490' },
    { level: 55, kind: 'emoji', id: 'u1f635' },
    { level: 56, kind: 'phrase', id: 'line_27' },
    { level: 57, kind: 'throw', id: 'u1f9fb' },
    { level: 58, kind: 'emoji', id: 'u1f97a' },
    { level: 59, kind: 'phrase', id: 'line_28' },
    { level: 60, kind: 'throw', id: 'u1f9f8' },
    { level: 61, kind: 'emoji', id: 'u1f925' },
    { level: 62, kind: 'phrase', id: 'line_29' },
    { level: 63, kind: 'throw', id: 'u1f96c' },
    { level: 64, kind: 'emoji', id: 'u1f913' },
    { level: 65, kind: 'phrase', id: 'line_30' },
    { level: 66, kind: 'throw', id: 'u1f381' },
    { level: 67, kind: 'emoji', id: 'u1f608' },
    { level: 68, kind: 'phrase', id: 'line_31' },
    { level: 69, kind: 'throw', id: 'u1f967' },
    { level: 70, kind: 'emoji', id: 'u1f920' },
    { level: 71, kind: 'phrase', id: 'line_32' },
    { level: 72, kind: 'throw', id: 'u1f942' },
    { level: 73, kind: 'emoji', id: 'u1f633' },
    { level: 74, kind: 'phrase', id: 'line_33' },
    { level: 75, kind: 'throw', id: 'u1f41f' },
    { level: 76, kind: 'emoji', id: 'u1f976' },
    { level: 77, kind: 'phrase', id: 'line_34' },
    { level: 78, kind: 'throw', id: 'u1f48e' },
    { level: 79, kind: 'emoji', id: 'u1f921' },
    { level: 80, kind: 'phrase', id: 'line_35' },
    { level: 81, kind: 'throw', id: 'u1f9ca' },
    { level: 82, kind: 'emoji', id: 'u1f62e' },
    { level: 83, kind: 'phrase', id: 'line_36' },
    { level: 84, kind: 'throw', id: 'u1f3c6' },
    { level: 85, kind: 'emoji', id: 'u1fae3' },
    { level: 86, kind: 'phrase', id: 'line_37' },
    { level: 87, kind: 'throw', id: 'u1f349' },
    { level: 88, kind: 'emoji', id: 'u1f917' },
    { level: 89, kind: 'phrase', id: 'line_38' },
    { level: 90, kind: 'throw', id: 'u1f396' },
    { level: 91, kind: 'emoji', id: 'u1fae1' },
    { level: 92, kind: 'phrase', id: 'line_39' },
    { level: 93, kind: 'throw', id: 'u1f9a8' },
    { level: 94, kind: 'emoji', id: 'u1f63c' },
    { level: 95, kind: 'phrase', id: 'line_40' },
    { level: 96, kind: 'emoji', id: 'u1f911' },
    { level: 97, kind: 'emoji', id: 'u1f978' },
    { level: 98, kind: 'phrase', id: 'line_41' },
    { level: 99, kind: 'throw', id: 'u1f4a3' },
    { level: 100, kind: 'throw', id: 'u1f451' },
];
// Stable grant keys keep already paid levels paid across balance changes.
for (var rewardLevel = 2; rewardLevel <= PROGRESS.maxLevel; rewardLevel++) {
    LEVEL_REWARDS.push({ level: rewardLevel, kind: 'chips', id: 'level_' + rewardLevel, amount: rewardLevel % 10 === 0 ? 100 : 25 });
}
CLUB_TIERS.forEach(function (tier) {
    LEVEL_REWARDS.push({ level: tier.level, kind: 'club', id: String(tier.percent) });
});
/** Per user: the owned items and those not shown yet, {items, unseen} (`RewardsBox`). */
var LEVEL_ITEMS_KEY = 'level_items';
/** Per user: counted prizes already paid and those not shown yet, {paid, unseen} (`GrantsBox`). */
var LEVEL_GRANTS_KEY = 'level_grants';
/** Keys one bc_rewards_seen may carry. */
var REWARD_KEYS_MAX = 200;
/** A public table's bot shows a level of 1..this, like a regular of the club. */
var BOT_LEVELS = 12;
var COLLECTION = 'bluff';
/** Per user, key = game id: the prize of that game was given (written with the chips, create-only). Server-only. */
var PRIZE_RECEIPTS = 'prize_receipts';
/** Per user, key = game id: a prize the table could not pay, {record, meta}; paid by settlePendingPrizes. Server-only. */
var PRIZE_PENDING = 'prize_pending';
/** Per user: key = day (UTC, `2026-12-27`) → ContractDay; key `latest` → ContractPointer. Server-only. */
var CONTRACTS = 'contracts';
/** Per user, key = game id: what this game gave to the contracts (create-only, whatever it gave). Server-only. */
var CONTRACT_RECEIPTS = 'contract_receipts';
/** Per user, key = game id: a game whose contracts could not be counted yet, {facts, ended}. Server-only. */
var CONTRACT_PENDING = 'contract_pending';
/** «Подарок клуба» (club_gift.ts): envelopes in a cycle and the catalogue of version 1. A claim names the id it
 *  saw; a received envelope keeps the amount it was paid with. Not a level reward, opens no reaction. */
var CLUB_GIFT_CYCLE = 7;
var CLUB_GIFT_SCHEDULE = {
    id: 'v1',
    rewards: [5, 5, 10, 10, 15, 15, 40].map(function (n) { return { kind: 'chips', amount: n }; }),
};
/** Per user, in COLLECTION: the one ClubGiftState. Server-only. */
var CLUB_GIFT_KEY = 'club_gift_v1';
/** Claim attempts after a version conflict. */
var CLUB_GIFT_ATTEMPTS = 3;
var ROOM_CODES = 'room_codes';
var ROOM_CODE_ALPHABET = 'ABCDEFGHJKLMNPQRSTUVWXYZ23456789';
var ROOM_CODE_LENGTH = 6;
var MATCH_MODULE = 'bluff_table';
/** Owner of global storage (room codes, reports). */
var SYSTEM_USER = '00000000-0000-0000-0000-000000000000';
/** Storage object (owner SYSTEM_USER) with the live settings that differ from their defaults. */
var TUNING_COLLECTION = 'server_config';
var TUNING_KEY = 'tuning';
// Probability of using the tactical policy. Each paid tier adds one step.
var BOT_TACTICAL_CHANCE = [0, 0.10, 0.22, 0.34, 0.46, 0.58, 0.70, 0.82, 0.92, 1];
var BOT_RATING_CUTS = [1250, 1400, 1600, 1750];
// Fractions of this table's configured search duration. Never exclude a human by rating.
var SKILL = {
    initial: 1500, deviation: 350, volatility: 0.06, tau: 0.5,
    bands: [{ from: 0, gap: 100 }, { from: 0.4, gap: 200 }, { from: 0.7, gap: 400 }, { from: 0.9, gap: Infinity }]
};
// Live settings (TUNING in config.ts): bounds and captions of every field and the pure checks
// behind RPC bc_admin_tuning and the per-table load (store.ts loadTuning). No Nakama calls here:
// npm test runs this file in node.
var TUNING_FIELDS = [
    { key: 'searchSec', group: 'Поиск и ход', label: 'Поиск: ждать игроков, потом боты', unit: 'с', min: 3, max: 180, int: false },
    { key: 'turnSec', group: 'Поиск и ход', label: 'Таймер хода за общим столом', unit: 'с', min: 5, max: 120, int: false },
    { key: 'turnGraceSec', group: 'Поиск и ход', label: 'Запас к таймеру на анимации', unit: 'с', min: 0, max: 10, int: false },
    { key: 'offlineTurnSec', group: 'Поиск и ход', label: 'Отключившегося заменяют через', unit: 'с', min: 5, max: 300, int: false },
    { key: 'awaySkips', group: 'Поиск и ход', label: 'Пропусков подряд до «отошёл»', unit: '', min: 1, max: 10, int: true },
    { key: 'revealSec', group: 'Поиск и ход', label: 'Пауза на открытой карте', unit: 'с', min: 0.5, max: 10, int: false },
    { key: 'botMinSec', group: 'Боты', label: 'Раздумья бота: от', unit: 'с', min: 0, max: 30, int: false },
    { key: 'botMaxSec', group: 'Боты', label: 'Раздумья бота: до', unit: 'с', min: 0, max: 30, int: false },
    { key: 'autoMinSec', group: 'Боты', label: 'Ход за отошедшего: от', unit: 'с', min: 0, max: 10, int: false },
    { key: 'autoMaxSec', group: 'Боты', label: 'Ход за отошедшего: до', unit: 'с', min: 0, max: 10, int: false },
    { key: 'botDelayScale', group: 'Боты', label: 'Множитель всех задержек ботов', unit: '×', min: 0, max: 5, int: false },
    { key: 'botReactChance', group: 'Боты', label: 'Шанс реакции бота на вскрытие (0–1)', unit: '', min: 0, max: 1, int: false },
    { key: 'interludeSec', group: 'Стол', label: 'Пауза между раздачами серии', unit: 'с', min: 3, max: 120, int: false },
    { key: 'finishedSec', group: 'Стол', label: 'Стол открыт после конца', unit: 'с', min: 10, max: 600, int: false },
    { key: 'rematchSec', group: 'Стол', label: 'Реванш: сбор игроков (0 — выключен)', unit: 'с', min: 0, max: 60, int: false },
    { key: 'emptyRoomSec', group: 'Стол', label: 'Пустая комната закрывается через', unit: 'с', min: 5, max: 600, int: false },
    { key: 'reactGapSec', group: 'Реакции', label: 'Реакции: пауза между двумя', unit: 'с', min: 0, max: 30, int: false },
    { key: 'reactWindowSec', group: 'Реакции', label: 'Реакции: окно подсчёта', unit: 'с', min: 1, max: 120, int: false },
    { key: 'reactMax', group: 'Реакции', label: 'Реакции: не больше за окно', unit: '', min: 1, max: 20, int: true },
    { key: 'startingChips', group: 'Экономика', label: 'Фишки нового игрока', unit: '', min: 0, max: 100000, int: true },
    { key: 'awardCap', group: 'Экономика', label: 'Бонусы мастерства: не больше за партию (0 — выключены)', unit: '', min: 0, max: 20, int: true },
    { key: 'contracts', group: 'Контракты дня', label: 'Включены (1) или выключены (0)', unit: '', min: 0, max: 1, int: true },
    { key: 'contractEasy', group: 'Контракты дня', label: 'Лёгкая цель, фишки (с нового дня игрока)', unit: '', min: 0, max: 200, int: true },
    { key: 'contractMid', group: 'Контракты дня', label: 'Средняя цель, фишки (с нового дня игрока)', unit: '', min: 0, max: 200, int: true },
    { key: 'contractHard', group: 'Контракты дня', label: 'Сложная цель, фишки (с нового дня игрока)', unit: '', min: 0, max: 200, int: true },
    { key: 'contractChest', group: 'Контракты дня', label: 'Сундук за все три, фишки (с нового дня игрока)', unit: '', min: 0, max: 200, int: true },
    { key: 'clubGift', group: 'Подарок клуба', label: 'Включён (1) или выключен (0)', unit: '', min: 0, max: 1, int: true },
];
/** Pairs [low, high]: the value tables get for low may not exceed high. */
var TUNING_ORDER = [['botMinSec', 'botMaxSec'], ['autoMinSec', 'autoMaxSec'], ['reactGapSec', 'reactWindowSec']];
function tuningField(key) {
    for (var i = 0; i < TUNING_FIELDS.length; i++)
        if (TUNING_FIELDS[i].key === key)
            return TUNING_FIELDS[i];
    return null;
}
/** Why a value does not fit its field: '' when it does. */
function tuningValueError(field, value) {
    if (typeof value !== 'number' || !isFinite(value))
        return 'not_number';
    if (field.int && value % 1 !== 0)
        return 'not_integer';
    if (value < field.min || value > field.max)
        return 'out_of_range';
    return '';
}
function mergeTuning(base, overrides) {
    var merged = {};
    for (var key in base)
        merged[key] = base[key];
    for (var k in overrides)
        merged[k] = overrides[k];
    return merged;
}
/** The first order pair the values break, else null. */
function tuningOrderBroken(values) {
    for (var i = 0; i < TUNING_ORDER.length; i++) {
        var pair = TUNING_ORDER[i];
        if (values[pair[0]] > values[pair[1]])
            return pair;
    }
    return null;
}
/** Code defaults with the local.yml presets (BC_*); a preset that does not fit is skipped and named in `problems`. */
function tuningBase(env, problems) {
    var base = mergeTuning(TUNING, {});
    if (!env)
        return base;
    for (var name in TUNING_ENV) {
        if (env[name] === undefined || env[name] === '')
            continue;
        var field = tuningField(TUNING_ENV[name]);
        var value = Number(env[name]);
        if (field && tuningValueError(field, value) === '')
            base[field.key] = value;
        else
            problems.push(name);
    }
    return base;
}
/** Stored overrides that still fit their fields and the order pairs (hand edits in the Nakama
 *  console are not checked); the rest is dropped and named in `dropped`. */
function cleanTuning(base, stored) {
    var overrides = {};
    var dropped = [];
    if (stored && typeof stored === 'object') {
        for (var key in stored) {
            var field = tuningField(key);
            if (field && tuningValueError(field, stored[key]) === '')
                overrides[key] = stored[key];
            else
                dropped.push(key);
        }
    }
    var pair = tuningOrderBroken(mergeTuning(base, overrides));
    while (pair) {
        var removed = false;
        for (var j = 0; j < 2; j++) {
            if (pair[j] in overrides) {
                delete overrides[pair[j]];
                dropped.push(pair[j]);
                removed = true;
            }
        }
        if (!removed)
            break; // the base itself breaks the pair: nothing stored to blame
        pair = tuningOrderBroken(mergeTuning(base, overrides));
    }
    return { overrides: overrides, dropped: dropped };
}
/** Applies a patch (key → number, or null to drop the override) to the overrides; a value equal
 *  to the base drops the override too. All or nothing: the first problem comes back in `error`
 *  (not_number, not_integer, out_of_range, unknown_key, min_over_max, bad_patch) with its key. */
function patchTuning(base, overrides, patch) {
    var next = {};
    for (var o in overrides)
        next[o] = overrides[o];
    if (!patch || typeof patch !== 'object' || patch instanceof Array)
        return { overrides: overrides, error: 'bad_patch', key: '' };
    for (var key in patch) {
        var field = tuningField(key);
        if (!field)
            return { overrides: overrides, error: 'unknown_key', key: key };
        var value = patch[key];
        if (value === null) {
            delete next[key];
            continue;
        }
        var problem = tuningValueError(field, value);
        if (problem)
            return { overrides: overrides, error: problem, key: key };
        if (value === base[key])
            delete next[key];
        else
            next[key] = value;
    }
    var pair = tuningOrderBroken(mergeTuning(base, next));
    if (pair)
        return { overrides: overrides, error: 'min_over_max', key: pair[0] };
    return { overrides: next, error: '', key: '' };
}
/** What tables get differently after a change: [key, from, to] per field. */
function tuningChanges(base, before, after) {
    var a = mergeTuning(base, before);
    var b = mergeTuning(base, after);
    var changes = [];
    for (var i = 0; i < TUNING_FIELDS.length; i++) {
        var key = TUNING_FIELDS[i].key;
        if (a[key] !== b[key])
            changes.push([key, a[key], b[key]]);
    }
    return changes;
}
/** One row per field for the admin panel: caption, bounds, the code default, the base (default +
 *  local.yml), the override (null when none) and the value new tables get. */
function tuningReport(base, overrides) {
    var merged = mergeTuning(base, overrides);
    return TUNING_FIELDS.map(function (f) {
        return {
            key: f.key, group: f.group, label: f.label, unit: f.unit, min: f.min, max: f.max, int: f.int,
            'default': TUNING[f.key], base: base[f.key],
            override: f.key in overrides ? overrides[f.key] : null, value: merged[f.key],
        };
    });
}
// Player names: checking a chosen name and random «Хитрый Лис» suggestions (pure functions).
/** Parts a name may not contain (lowercase, «ё» read as «е»). Moderation list: extend it from reports. */
var NAME_BANNED = [
    'хуй', 'хуе', 'хуи', 'пизд', 'ебат', 'ебан', 'ебал', 'ебуч', 'еблан', 'бляд', 'блят', 'мудак', 'мудил',
    'пидор', 'пидар', 'залуп', 'шлюх', 'fuck', 'shit', 'bitch', 'admin', 'админ', 'модератор',
];
// Characters are checked by their codes: explicit ranges, no dependence on the regex engine of
// Nakama's JS runtime.
function isNameLetter(code) {
    return (code >= 65 && code <= 90) || (code >= 97 && code <= 122) // A-Z a-z
        || (code >= 0x410 && code <= 0x44f) || code === 0x401 || code === 0x451; // А-я Ё ё
}
/** Letters, digits, space, dot, dash, underscore. */
function isNameChar(code) {
    return isNameLetter(code) || (code >= 48 && code <= 57) || code === 32 || code === 46 || code === 45 || code === 95;
}
function nameCharsOk(name) {
    var letter = false;
    for (var i = 0; i < name.length; i++) {
        var code = name.charCodeAt(i);
        if (!isNameChar(code))
            return false;
        if (isNameLetter(code))
            letter = true;
    }
    return letter;
}
/** Lowercase, «ё» → «е», separators dropped: «Х.у-Й» → «хуй». */
function plainName(text) {
    var lower = text.toLowerCase().split('ё').join('е');
    var out = '';
    for (var i = 0; i < lower.length; i++) {
        var ch = lower.charAt(i);
        if (ch !== ' ' && ch !== '.' && ch !== '-' && ch !== '_')
            out += ch;
    }
    return out;
}
var NAME_ADJECTIVES = ['Хитрый', 'Ловкий', 'Тихий', 'Смелый', 'Хмурый', 'Весёлый', 'Мудрый', 'Быстрый',
    'Честный', 'Дерзкий', 'Сонный', 'Шустрый', 'Важный', 'Лукавый'];
var NAME_NOUNS_M = ['Лис', 'Кот', 'Барсук', 'Филин', 'Ёж', 'Енот', 'Волк', 'Ворон', 'Шулер', 'Джокер', 'Туз', 'Валет'];
var NAME_NOUNS_F = ['Лиса', 'Сова', 'Кошка', 'Белка', 'Рысь', 'Сорока', 'Дама', 'Выдра'];
/** Trimmed name with single spaces, or the reason it is refused. */
function checkName(raw, minLen, maxLen) {
    var name = String(raw === undefined || raw === null ? '' : raw).replace(/\s+/g, ' ').trim();
    if (name.length < minLen)
        return { name: name, error: 'name_short' };
    if (name.length > maxLen)
        return { name: name, error: 'name_long' };
    if (!nameCharsOk(name))
        return { name: name, error: 'name_chars' };
    var plain = plainName(name);
    for (var i = 0; i < NAME_BANNED.length; i++) {
        if (plain.indexOf(plainName(NAME_BANNED[i])) >= 0)
            return { name: name, error: 'name_banned' };
    }
    return { name: name, error: '' };
}
/** Feminine form of a hard-stem adjective: «Хитрый» → «Хитрая», «Тихий» → «Тихая». */
function feminine(adjective) {
    var ending = adjective.slice(-2);
    return ending === 'ый' || ending === 'ий' || ending === 'ой' ? adjective.slice(0, -2) + 'ая' : adjective;
}
/** «Хитрый Лис» / «Хитрая Лиса»; `rand` returns [0, 1). */
function randomName(rand) {
    var pick = function (list) { return list[Math.floor(rand() * list.length) % list.length]; };
    var adjective = pick(NAME_ADJECTIVES);
    var total = NAME_NOUNS_M.length + NAME_NOUNS_F.length;
    if (Math.floor(rand() * total) < NAME_NOUNS_M.length)
        return adjective + ' ' + pick(NAME_NOUNS_M);
    return feminine(adjective) + ' ' + pick(NAME_NOUNS_F);
}
// BluffCards rules: one deal («партия») and the table result («серия» / быстрая игра).
// Pure logic, no Nakama types: the match handler owns timers, seats and messages.
// Source of truth: concept/rules.md. Cards are ints 0..51, rank = card / 4 (0 = «2» … 12 = «Т»).
var RANK_COUNT = 13;
var DECK_SIZE = 52;
var SIX_RANK = 4; // Card IDs 16..51 keep their original suits and artwork.
var SHORT_HAND = 6;
/** Hand size by players in the deal (concept/rules.md «Раздача и добор»). */
var HAND_SMALL_TABLE = 7;
var HAND_LARGE_TABLE = 5;
var SMALL_TABLE_MAX = 4;
function rankOf(card) {
    return Math.floor(card / 4);
}
/** mulberry32: small deterministic PRNG; the seed comes from a crypto source (match).
 *  A class with plain number state: Nakama keeps match state as plain data between calls. */
var SeedRng = /** @class */ (function () {
    function SeedRng(seed) {
        this.a = seed >>> 0;
    }
    SeedRng.prototype.next = function () {
        this.a = (this.a + 0x6d2b79f5) >>> 0;
        var t = this.a;
        t = Math.imul(t ^ (t >>> 15), t | 1);
        t ^= t + Math.imul(t ^ (t >>> 7), t | 61);
        return ((t ^ (t >>> 14)) >>> 0) / 4294967296;
    };
    return SeedRng;
}());
function makeRng(seed) {
    return new SeedRng(seed);
}
function randInt(rng, n) {
    return Math.floor(rng.next() * n);
}
function shuffled(items, rng) {
    var copy = items.slice();
    for (var i = copy.length - 1; i > 0; i--) {
        var j = randInt(rng, i + 1);
        var tmp = copy[i];
        copy[i] = copy[j];
        copy[j] = tmp;
    }
    return copy;
}
function fullDeck() {
    var deck = [];
    for (var c = 0; c < DECK_SIZE; c++)
        deck.push(c);
    return deck;
}
function handSizeFor(players) {
    return players <= SMALL_TABLE_MAX ? HAND_SMALL_TABLE : HAND_LARGE_TABLE;
}
var Deal = /** @class */ (function () {
    /** `seats` in clockwise order; `first` is an index into it. `deck` (top = last) only for scripted deals. */
    function Deal(seats, first, rng, deck, tableSize) {
        if (tableSize === void 0) { tableSize = seats.length; }
        this.pile = [];
        this.packet = [];
        /** Sizes of the packets in the pile (oldest first), for the table fan. */
        this.packets = [];
        this.playedBy = {}; // Own cards remembered until collection.
        this.last = -1;
        this.rank = -1;
        this.phase = 'open';
        this.reveal = null;
        this.exitCount = 0;
        this.rounds = 0;
        this.events = [];
        this.players = [];
        for (var i = 0; i < seats.length; i++)
            this.players.push({ seat: seats[i], hand: [], minus: [], exit: 0 });
        this.minRank = tableSize === 4 ? SIX_RANK : 0;
        this.deck = deck ? deck.slice() : shuffled(fullDeck().slice(this.minRank * 4), rng);
        this.handSize = this.minRank ? SHORT_HAND : handSizeFor(seats.length);
        this.first = first;
        this.actor = first;
        this.opener = first;
        this.draw(first);
        this.actor = this.available(first);
        this.opener = this.actor;
        this.events.push({ t: 'turn', seat: -1, to: this.players[this.actor].seat });
    }
    Deal.prototype.dead = function () {
        var ranks = [];
        for (var i = 0; i < this.players.length; i++)
            ranks = ranks.concat(this.players[i].minus);
        return ranks;
    };
    Deal.prototype.isDead = function (rank) {
        return this.dead().indexOf(rank) >= 0;
    };
    /** The previous player put their last cards: the next one must check. */
    Deal.prototype.mandatory = function () {
        return this.phase === 'reply' && this.packet.length > 0 && this.last >= 0 && this.players[this.last].hand.length === 0;
    };
    Deal.prototype.indexOfSeat = function (seat) {
        for (var i = 0; i < this.players.length; i++)
            if (this.players[i].seat === seat)
                return i;
        return -1;
    };
    /** Next player with cards, starting at `index` (wraps). */
    Deal.prototype.available = function (index) {
        var n = this.players.length;
        for (var i = 0; i < n; i++) {
            var k = (((index + i) % n) + n) % n;
            if (this.players[k].hand.length > 0)
                return k;
        }
        return ((index % n) + n) % n;
    };
    /** Start a round («Сходить», phase open) or add to it («Перевести», phase reply). Returns an error code or ''. */
    Deal.prototype.play = function (index, cards, rank) {
        if (this.phase !== 'open' && this.phase !== 'reply')
            return 'bad_phase';
        if (index !== this.actor)
            return 'not_your_turn';
        if (this.mandatory())
            return 'must_check';
        var p = this.players[index];
        if (!cards || cards.length === 0)
            return 'no_cards';
        for (var i = 0; i < cards.length; i++) {
            if (cards.indexOf(cards[i]) !== i)
                return 'duplicate_card';
            if (p.hand.indexOf(cards[i]) < 0)
                return 'card_not_in_hand';
        }
        var opening = this.phase === 'open';
        if (opening) {
            if (typeof rank !== 'number' || rank % 1 !== 0 || rank < this.minRank || rank >= RANK_COUNT)
                return 'bad_rank';
            if (this.isDead(rank))
                return 'dead_rank';
            this.opener = index;
            this.rank = rank;
        }
        this.playedBy[index] = (this.playedBy[index] || []).concat(cards);
        this.packet = cards.slice();
        this.packets.push(cards.length);
        this.pile = this.pile.concat(cards);
        p.hand = p.hand.filter(function (c) { return cards.indexOf(c) < 0; });
        this.last = index;
        this.actor = this.available(index + 1);
        this.phase = 'reply';
        this.events.push({ t: 'play', seat: p.seat, count: cards.length, rank: this.rank, open: opening, cards: cards.slice() });
        this.events.push({ t: 'turn', seat: p.seat, to: this.players[this.actor].seat });
        return '';
    };
    /** «Не верю»: open exactly one card of the last packet. */
    Deal.prototype.check = function (index, pick) {
        if (this.phase !== 'reply')
            return 'bad_phase';
        if (index !== this.actor)
            return 'not_your_turn';
        if (this.packet.length === 0)
            return 'nothing_to_check';
        if (typeof pick !== 'number' || pick % 1 !== 0 || pick < 0 || pick >= this.packet.length)
            return 'bad_pick';
        var card = this.packet[pick];
        var truth = rankOf(card) === this.rank;
        var loser = truth ? index : this.last;
        this.reveal = { pick: pick, card: card, truth: truth, loser: loser, checker: index, rank: this.rank, count: this.pile.length };
        this.phase = 'reveal';
        this.events.push({
            t: 'reveal', pick: pick, seat: this.players[index].seat, card: card, truth: truth,
            loser: this.players[loser].seat, count: this.pile.length, rank: this.rank,
        });
        return '';
    };
    /** After the reveal pause: the loser takes the pile, fours burn, everybody draws, the next round opens. */
    Deal.prototype.settle = function () {
        if (this.phase !== 'reveal' || !this.reveal)
            return;
        var r = this.reveal;
        var loser = this.players[r.loser];
        this.events.push({ t: 'collect', seat: loser.seat, count: this.pile.length, cards: this.pile.slice() });
        loser.hand = loser.hand.concat(this.pile);
        this.takeFours(loser);
        this.packet = [];
        this.pile = [];
        this.packets = [];
        this.playedBy = {};
        this.draw(this.opener);
        var n = this.players.length;
        for (var i = 0; i < n; i++) {
            var p = this.players[(this.opener + i) % n];
            if (p.hand.length === 0 && this.deck.length === 0 && p.exit === 0) {
                p.exit = ++this.exitCount;
                this.events.push({ t: 'out', seat: p.seat, count: p.exit });
            }
        }
        var from = this.players[r.checker].seat;
        this.actor = this.available(r.checker + (r.truth ? 1 : 0));
        this.opener = this.actor;
        this.rank = -1;
        this.last = -1;
        this.rounds++;
        this.reveal = null;
        if (this.dead().length === RANK_COUNT - this.minRank) {
            this.phase = 'done';
            this.events.push({ t: 'done', seat: -1 });
        }
        else {
            this.phase = 'open';
            this.events.push({ t: 'turn', seat: from, to: this.players[this.actor].seat });
        }
    };
    /** Quick-game order: fewer minuses first, then who left the deal earlier. */
    Deal.prototype.standings = function () {
        var list = [];
        for (var i = 0; i < this.players.length; i++) {
            var p = this.players[i];
            list.push({ seat: p.seat, minus: p.minus.length, exit: p.exit === 0 ? 1000 + i : p.exit });
        }
        list.sort(function (a, b) { return a.minus - b.minus || a.exit - b.exit; });
        return list;
    };
    /** Drain the events produced since the last call. */
    Deal.prototype.takeEvents = function () {
        var out = this.events;
        this.events = [];
        return out;
    };
    /** Any four of a rank in the hand leaves at once as an open minus. Returns how many fours burned. */
    Deal.prototype.takeFours = function (p) {
        var burned = 0;
        for (var rank = 0; rank < RANK_COUNT; rank++) {
            var same = p.hand.filter(function (c) { return rankOf(c) === rank; });
            if (same.length !== 4)
                continue;
            p.minus.push(rank);
            p.hand = p.hand.filter(function (c) { return rankOf(c) !== rank; });
            this.events.push({ t: 'four', seat: p.seat, rank: rank, count: 4, cards: same });
            burned++;
        }
        return burned;
    };
    /** The deck is dealt one card at a time around the table from `first`, past those who have left or
     *  hold a full hand, until every hand is full or the deck is empty: a short deck is shared evenly.
     *  A four burns as soon as it forms and its player is short of cards again. */
    Deal.prototype.draw = function (first) {
        var n = this.players.length;
        var dealt = true;
        while (dealt) {
            dealt = false;
            for (var offset = 0; offset < n && this.deck.length > 0; offset++) {
                var p = this.players[(first + offset) % n];
                if (p.exit !== 0 || p.hand.length >= this.handSize)
                    continue;
                var card = this.deck.pop();
                p.hand.push(card);
                this.events.push({ t: 'draw', seat: p.seat, count: 1, cards: [card] });
                this.takeFours(p);
                dealt = true;
            }
        }
    };
    return Deal;
}());
/** One table: a quick game (one deal) or a series to one winner («На вылет»). */
var Series = /** @class */ (function () {
    function Series(mode, seats, publicTable) {
        if (publicTable === void 0) { publicTable = false; }
        /** Eliminated groups in order (first group left first). */
        this.eliminated = [];
        this.dealNo = 0;
        this.firstSeat = -1;
        this.lastResult = null;
        this.quickOrder = [];
        this.cup = publicTable && mode === 'series' && seats.length === 6;
        this.mode = mode;
        this.seats = seats.slice();
        this.alive = seats.slice();
    }
    /** First deal: random player; later: next alive player clockwise after the previous starter. */
    Series.prototype.nextDeal = function (rng, deck) {
        var first;
        if (this.firstSeat < 0) {
            first = randInt(rng, this.alive.length);
        }
        else {
            var at = this.seats.indexOf(this.firstSeat);
            var seat = this.firstSeat;
            for (var i = 1; i <= this.seats.length; i++) {
                seat = this.seats[(at + i) % this.seats.length];
                if (this.alive.indexOf(seat) >= 0)
                    break;
            }
            first = this.alive.indexOf(seat);
        }
        this.firstSeat = this.alive[first];
        this.dealNo++;
        return new Deal(this.alive, first, rng, deck, this.cup && this.dealNo === 2 ? 4 : this.seats.length);
    };
    /** A safe personal result while the rest of the table keeps playing. */
    Series.prototype.decidedPlace = function (deal, seat) {
        if (deal.phase === 'done' || this.alive.indexOf(seat) < 0)
            return;
        if (this.mode !== 'quick' && !(this.cup && this.dealNo === 2))
            return;
        var me = deal.players[deal.indexOfSeat(seat)];
        if (!me || !me.exit)
            return;
        var left = RANK_COUNT - deal.minRank - deal.dead().length;
        var place = 1;
        for (var i = 0; i < deal.players.length; i++) {
            var p = deal.players[i];
            if (this.alive.indexOf(p.seat) < 0)
                continue;
            var gap = me.minus.length - p.minus.length;
            if (gap < 0 || (gap === 0 && (!p.exit || p.exit >= me.exit)))
                continue;
            // A later tie favours me. In the cup even an exited leader may surrender.
            if (this.cup || (!p.exit && gap <= left))
                return;
            place++;
        }
        return place;
    };
    /** Only at a resolved round boundary. Each unburned rank can add one minus.
     * An exited player cannot gain any and wins a tie against any active player.
     * In qualifying only the order inside the top four may still change. */
    Series.prototype.stopIfDecided = function (deal) {
        if (!this.cup || deal.phase !== 'open' || deal.rounds === 0 || deal.pile.length)
            return false;
        var left = RANK_COUNT - deal.minRank - deal.dead().length;
        var alive = this.alive;
        var order = deal.standings().filter(function (s) { return alive.indexOf(s.seat) >= 0; });
        for (var j = this.dealNo === 1 ? 4 : 1; j < order.length; j++) {
            for (var i = 0; i < j; i++) {
                var better = order[i];
                if (better.exit >= 1000 && better.minus + left >= order[j].minus)
                    return false;
            }
        }
        if (deal.events.length && deal.events[deal.events.length - 1].t === 'turn')
            deal.events.pop();
        deal.phase = 'done';
        deal.events.push({ t: 'done', seat: -1 });
        return true;
    };
    Series.prototype.finishDeal = function (deal) {
        var standings = deal.standings();
        var out = [];
        if (this.cup) {
            var eligible = this.alive;
            var ranked = standings.filter(function (s) { return eligible.indexOf(s.seat) >= 0; });
            var keep = this.dealNo === 1 ? 4 : 1;
            for (var k = ranked.length - 1; k >= keep; k--) {
                out.push(ranked[k].seat);
                this.eliminated.push([ranked[k].seat]);
            }
            this.alive = eligible.filter(function (seat) { return out.indexOf(seat) < 0; });
        }
        else if (this.mode === 'series') {
            // A seat surrendered during the deal is already out: a bot only played its cards.
            var alive = this.alive;
            var rated = standings.filter(function (s) { return alive.indexOf(s.seat) >= 0; });
            var worst = rated[rated.length - 1].minus;
            for (var i = 0; i < rated.length; i++)
                if (rated[i].minus === worst)
                    out.push(rated[i].seat);
            // A 3–3–3 tie on the short deck repeats the deal without eliminating anyone.
            if (out.length === this.alive.length)
                out = [];
            if (out.length > 0) {
                this.eliminated.push(out);
                this.alive = this.alive.filter(function (s) { return out.indexOf(s) < 0; });
            }
        }
        else {
            this.quickOrder = standings;
        }
        this.lastResult = { standings: standings, out: out };
        return this.lastResult;
    };
    /** «Сдаться»: the seat leaves the series at once, below everyone still in it. False = nothing to surrender. */
    Series.prototype.surrender = function (seat) {
        if (this.mode !== 'series' || this.alive.length <= 1 || this.alive.indexOf(seat) < 0)
            return false;
        this.alive = this.alive.filter(function (s) { return s !== seat; });
        this.eliminated.push([seat]);
        return true;
    };
    Series.prototype.isOver = function () {
        return this.mode === 'quick' ? this.dealNo > 0 && this.lastResult !== null : this.alive.length <= 1;
    };
    /** Place groups from the first place down (ties share a group). */
    Series.prototype.placements = function () {
        if (this.mode === 'quick')
            return this.quickOrder.map(function (s) { return [s.seat]; });
        var groups = [];
        if (this.alive.length > 0)
            groups.push(this.alive.slice());
        for (var i = this.eliminated.length - 1; i >= 0; i--)
            groups.push(this.eliminated[i].slice());
        return groups;
    };
    return Series;
}());
/** Free public tables (concept/economy.md): coins by place, per mode and seat count. */
var FREE_PRIZES = {
    quick: { 4: [30, 15, 5, 5], 6: [40, 20, 10, 5, 5, 5] },
    series: { 4: [120, 60, 20, 10], 6: [180, 90, 45, 15, 15, 15] },
};
/** Paid club: the bank is every seat's fee; shares of it by place, per seat count. */
var PAID_SHARES = {
    4: [0.7, 0.3],
    6: [0.5, 0.3, 0.2],
};
var PAID_FEES = [100, 500, 2500, 10000, 50000];
/**
 * Coins per seat. Tied players share the prizes of the places they occupy;
 * the remainder goes to the first seats of the group.
 * kind: public | friends; fee > 0 only for the paid club; seats = table size.
 */
function prizesFor(placements, kind, mode, fee, seats) {
    var coins = {};
    var shares = PAID_SHARES[seats] || [];
    var prizes = (FREE_PRIZES[mode] || {})[seats] || [];
    var start = 0;
    for (var g = 0; g < placements.length; g++) {
        var group = placements[g];
        var pool = 0;
        for (var k = 0; k < group.length; k++) {
            var place = start + k;
            if (kind !== 'public')
                continue;
            if (fee > 0)
                pool += Math.round(fee * seats * (shares[place] || 0));
            else
                pool += prizes[place] || 0;
        }
        var each = Math.floor(pool / group.length);
        var rest = pool % group.length;
        for (var m = 0; m < group.length; m++)
            coins[group[m]] = each + (m < rest ? 1 : 0);
        start += group.length;
    }
    return coins;
}
/**
 * Lobby catalog of the public tables for the given seat counts: the first prize of every free table
 * and the bank shares (percent) of the paid club. The client shows these numbers and keeps no rules.
 */
function tableCatalog(sizes) {
    var free = [];
    var paid = [];
    var modes = ['quick', 'series'];
    for (var m = 0; m < modes.length; m++) {
        for (var i = 0; i < sizes.length; i++) {
            if (!publicSizeFor(modes[m], sizes[i]))
                continue;
            var prizes = (FREE_PRIZES[modes[m]] || {})[sizes[i]] || [];
            free.push({ mode: modes[m], size: sizes[i], prize: prizes[0] || 0 });
        }
    }
    for (var j = 0; j < sizes.length; j++) {
        if (!publicSizeFor('series', sizes[j]))
            continue;
        var shares = PAID_SHARES[sizes[j]] || [];
        paid.push({ size: sizes[j], shares: shares.map(function (x) { return Math.round(x * 100); }) });
    }
    return { free_tables: free, paid_tables: paid };
}
/** 1-based place of a seat in the placements (shared places get the group's best place). */
function placeOf(placements, seat) {
    var start = 0;
    for (var g = 0; g < placements.length; g++) {
        if (placements[g].indexOf(seat) >= 0)
            return start + 1;
        start += placements[g].length;
    }
    return 0;
}
/** Net chips and prestige for each place, using the same calculation as settlement. */
function tournamentRewards() {
    var order = [[0], [1], [2], [3], [4], [5]];
    return [0].concat(PAID_FEES).map(function (fee) {
        var chips = prizesFor(order, 'public', 'series', fee, 6);
        var prestige = prestigeFor(order, 'public', fee, 6);
        return { fee: fee, places: order.map(function (_, seat) {
                return { net: chips[seat] - fee, prestige: prestige[seat] };
            }) };
    });
}
// «Момент партии»: one public episode of a finished public quick game, shown under its result.
// A check opened the only card of the claimed rank in a mixed packet. Pure logic over the deal;
// the match keeps the biggest such episode and puts it into the final view of a participant only.
/** The moment of the reveal now on the table, or null when it is no moment. */
function momentOf(deal) {
    var r = deal.reveal;
    if (deal.phase !== 'reveal' || !r || deal.last < 0)
        return null;
    var packet = deal.packet;
    if (packet.length < CONFIG.momentMinPacket)
        return null;
    var matches = 0;
    for (var i = 0; i < packet.length; i++)
        if (rankOf(packet[i]) === r.rank)
            matches++;
    if (matches !== 1 || rankOf(packet[r.pick]) !== r.rank)
        return null;
    return {
        packet: packet.slice(), pick: r.pick, rank: r.rank, taken: r.count,
        author: deal.players[deal.last].seat, checker: deal.players[r.checker].seat,
    };
}
/** Public quick tables only: keep the biggest moment, a later one wins a tie. */
function noteMoment(state) {
    if (state.kind !== 'public' || state.mode !== 'quick' || !state.deal)
        return;
    var m = momentOf(state.deal);
    if (!m)
        return;
    if (state.moment && m.taken < state.moment.taken)
        return;
    state.moment = m;
}
function newPersonal() {
    return { seats: {}, deeds: {}, pending: null };
}
function statsAt(tracker, seat) {
    if (!tracker.seats[seat])
        tracker.seats[seat] = { passedBluffs: 0, catches: 0, maxPile: 0 };
    return tracker.seats[seat];
}
function deedsAt(tracker, seat) {
    if (!tracker.deeds[seat])
        tracker.deeds[seat] = { moved: false, streak: 0, bestStreak: 0, masks: 0 };
    return tracker.deeds[seat];
}
// Called only after accepted actions. A timeout is automatic even before the seat is marked away.
function notePersonalStats(state, events, manual) {
    var deal = state.deal;
    if (!deal || state.kind !== 'public' || state.mode !== 'quick')
        return;
    var tracker = state.personal;
    for (var i = 0; i < events.length; i++) {
        var e = events[i];
        var prev = tracker.pending;
        if (manual && (e.t === 'play' || e.t === 'reveal'))
            deedsAt(tracker, e.seat).moved = true;
        if (e.t === 'play') {
            if (!e.open && prev && prev.bluff && prev.author >= 0 && prev.author !== e.seat) {
                statsAt(tracker, prev.author).passedBluffs++;
            }
            // play() already replaced the packet. Capture its properties for the next response.
            var rank = deal.rank;
            var truths = deal.packet.filter(function (card) { return rankOf(card) === rank; }).length;
            tracker.pending = {
                author: manual ? e.seat : -1, bluff: truths < deal.packet.length, mandatory: deal.mandatory(),
                count: deal.packet.length, truths: truths,
            };
        }
        else if (e.t === 'reveal' && prev) {
            tracker.pending = null;
            if (!e.truth && manual && !prev.mandatory)
                statsAt(tracker, e.seat).catches++;
            if (manual && !prev.mandatory) {
                var checker = deedsAt(tracker, e.seat);
                checker.streak = e.truth ? 0 : checker.streak + 1;
                checker.bestStreak = Math.max(checker.bestStreak, checker.streak);
            }
            if (e.truth && prev.author >= 0 && prev.author !== e.seat && prev.truths === 1 && prev.count >= CONFIG.awards.maskPacket) {
                deedsAt(tracker, prev.author).masks++;
            }
            var winner = e.truth ? prev.author : (manual ? e.seat : -1);
            if (winner >= 0 && winner !== e.loser) {
                var stats = statsAt(tracker, winner);
                stats.maxPile = Math.max(stats.maxPile, e.count || 0);
            }
        }
    }
}
// «Бонусы мастерства»: chips for good decisions in a public free quick game. Pure logic over the deal;
// prices, limits and thresholds are in CONFIG.awards. Only the seat's own player earns (`manual`): a person by
// their own moves, a table's bot by its moves (shown like a player's, never paid); never a timeout, an
// autopilot or a bot that plays for a person. The balance run (test/awards_balance.ts) uses this same file.
function newAwards(cap) {
    return { cap: cap, seats: {}, pending: null };
}
function awardSeat(tracker, seat) {
    if (!tracker.seats[seat])
        tracker.seats[seat] = { streak: 0, moved: false, items: [], no: 0 };
    if (tracker.bonuses && tracker.bonuses[seat])
        tracker.seats[seat].bonus = tracker.bonuses[seat];
    return tracker.seats[seat];
}
function awardTotal(items) {
    return items.reduce(function (sum, it) { return sum + it.coins; }, 0);
}
/** Give the earned kinds in order of importance, within limits and the cap. Returns what was really given. */
function giveAwards(who, earned, cap, cfg) {
    var given = [];
    for (var i = 0; i < cfg.rules.length; i++) {
        var rule = cfg.rules[i];
        if (earned.indexOf(rule.id) < 0)
            continue;
        var has = null;
        for (var k = 0; k < who.items.length; k++)
            if (who.items[k].id === rule.id)
                has = who.items[k];
        if (has && has.count >= rule.limit)
            continue;
        var base = who.basePaid === undefined ? awardTotal(who.items) : who.basePaid;
        var earnedBase = Math.min(rule.coins, cap - base);
        if (earnedBase <= 0)
            continue;
        var coins = earnedBase;
        if (who.bonus) {
            who.basePaid = base + earnedBase;
            coins = clubAmount(who.basePaid, who.bonus) - clubAmount(base, who.bonus);
        }
        if (!has) {
            has = { id: rule.id, count: 0, coins: 0 };
            who.items.push(has);
        }
        has.count++;
        has.coins += coins;
        given.push({ id: rule.id, count: 1, coins: coins });
    }
    return given;
}
/** Events of one accepted action. `manual`: the seat's own player made it, nobody for them. Call before the deal moves on. */
function noteAwards(tracker, deal, events, manual, cfg) {
    var out = [];
    function award(seat, earned) {
        var given = giveAwards(awardSeat(tracker, seat), earned, tracker.cap, cfg);
        if (given.length > 0)
            out.push({ no: ++awardSeat(tracker, seat).no, seat: seat, items: given });
    }
    for (var i = 0; i < events.length; i++) {
        var e = events[i];
        var prev = tracker.pending;
        if (e.t === 'play') {
            if (manual)
                awardSeat(tracker, e.seat).moved = true;
            if (!e.open && prev && prev.manual && prev.author !== e.seat && prev.truths === 0 && prev.count >= cfg.nervesPacket) {
                award(prev.author, ['nerves']);
            }
            // play() has already replaced the packet: keep what the answer to it needs.
            var rank = deal.rank;
            tracker.pending = {
                author: e.seat, manual: manual, count: deal.packet.length,
                truths: deal.packet.filter(function (c) { return rankOf(c) === rank; }).length, mandatory: deal.mandatory(),
            };
        }
        else if (e.t === 'reveal' && prev) {
            tracker.pending = null;
            if (manual)
                awardSeat(tracker, e.seat).moved = true;
            var earned = [];
            var big = (e.count || 0) >= cfg.fanPile && prev.author !== e.seat;
            if (e.truth) {
                if (manual && !prev.mandatory)
                    awardSeat(tracker, e.seat).streak = 0;
                if (!prev.manual || prev.author === e.seat)
                    continue;
                if (big)
                    earned.push('fan');
                if (prev.count >= cfg.maskPacket && prev.truths === 1)
                    earned.push('mask');
                award(prev.author, earned);
            }
            else if (manual && prev.author !== e.seat) {
                if (!prev.mandatory) {
                    earned.push('lens');
                    var who = awardSeat(tracker, e.seat);
                    if (++who.streak === cfg.seriesLength)
                        earned.push('series');
                    who.streak = who.streak % cfg.seriesLength;
                }
                if (big)
                    earned.push('fan');
                award(e.seat, earned);
            }
        }
    }
    return out;
}
/** «Безупречно», once the deal is over: no minuses, moved in person. */
function finishAwards(tracker, deal, seat, cfg) {
    var who = tracker.seats[seat];
    var index = deal.indexOfSeat(seat);
    if (who && who.moved && index >= 0 && deal.players[index].minus.length === 0)
        giveAwards(who, ['shield'], tracker.cap, cfg);
}
// «Контракты дня»: three goals a day on free public quick tables and a chest for all three. Pure logic,
// no Nakama calls: the day of a player, what one finished game adds to it, what it pays. Storage and money
// are in contracts_store.ts, prices in TUNING, the pool in CONFIG.contracts. The balance run
// (test/contracts_balance.ts) uses this same file.
var DAY_MS = 86400000;
/** Goals of one word: two of them never meet in one day. A win is a top place and a finished game, a run
 *  of catches is catches: one would do the other by itself. */
var CONTRACT_WORDS = {
    bluff: ['bluff'], 'catch': ['catch'], streak: ['catch'], pile: ['pile'], mask: ['mask'],
    finish: ['place', 'clean'], top: ['place'], win: ['place'], clean: ['clean'],
};
function noFacts() {
    return { bluff: 0, 'catch': 0, streak: 0, pile: 0, mask: 0, finish: 0, top: 0, clean: 0, win: 0 };
}
/** `place` as placeOf gives it (shared places are equal), `clean` = no minuses. No own move = nothing at all. */
function contractFacts(tracker, seat, place, size, clean) {
    var facts = noFacts();
    var deeds = tracker.deeds[seat];
    if (!deeds || !deeds.moved)
        return facts;
    var stats = tracker.seats[seat];
    if (stats) {
        facts.bluff = stats.passedBluffs;
        facts['catch'] = stats.catches;
        facts.pile = stats.maxPile;
    }
    facts.streak = deeds.bestStreak;
    facts.mask = deeds.masks;
    facts.finish = 1;
    facts.top = place >= 1 && place <= size / 2 ? 1 : 0;
    facts.win = place === 1 ? 1 : 0;
    facts.clean = clean ? 1 : 0;
    return facts;
}
/** Day of a moment (unix ms), UTC. */
function contractDayOf(ms) {
    return new Date(ms).toISOString().slice(0, 10);
}
function contractDayStart(day) {
    return Date.parse(day + 'T00:00:00.000Z');
}
function contractPrices(cfg, bonus) {
    if (bonus === void 0) { bonus = 0; }
    return bonusPrices({ tiers: [cfg.contractEasy, cfg.contractMid, cfg.contractHard], chest: cfg.contractChest }, bonus);
}
function bonusPrices(prices, bonus) {
    var values = clubPrices(prices.tiers.concat([prices.chest]), bonus);
    return { tiers: values.slice(0, -1), chest: values[values.length - 1] };
}
function goalsMeet(a, b) {
    return CONTRACT_WORDS[a.kind].some(function (w) { return CONTRACT_WORDS[b.kind].indexOf(w) >= 0; });
}
/** Every three goals (easy, middle, hard) that may meet in one day. */
function contractTriples(pool) {
    var out = [];
    var tier = function (n) { return pool.filter(function (r) { return r.tier === n; }); };
    tier(0).forEach(function (a) {
        tier(1).forEach(function (b) {
            if (goalsMeet(a, b))
                return;
            tier(2).forEach(function (c) {
                if (!goalsMeet(a, c) && !goalsMeet(b, c))
                    out.push([a, b, c]);
            });
        });
    });
    return out;
}
/** A player's goals for a day. The same on every device: it follows from the player and the day. `last` = ids
 *  of the day before (null = the very first day): at most one of them comes back. */
function pickContracts(pool, first, userId, day, last) {
    if (last === null) {
        var known = first.map(function (id) { return pool.filter(function (r) { return r.id === id; })[0]; });
        if (known.length === 3 && known.every(function (r) { return !!r; }))
            return known;
    }
    var all = contractTriples(pool);
    var fresh = all.filter(function (t) {
        return t.filter(function (r) { return (last || []).indexOf(r.id) >= 0; }).length < 2;
    });
    var from = fresh.length > 0 ? fresh : all;
    return from[hashString(day + '/' + userId) % from.length];
}
function newContractDay(day, rules, prices) {
    return {
        day: day, rev: 1, chest: { coins: prices.chest, claimed: false },
        goals: rules.map(function (r) {
            return { id: r.id, kind: r.kind, need: r.need, min: r.min, coins: prices.tiers[r.tier], have: 0 };
        }),
    };
}
function goalDone(goal) {
    return goal.have >= goal.need;
}
function contractsDone(day) {
    return day.goals.every(goalDone);
}
/** Adds one game to the day. `coins` = what the goals closed by it pay. */
function playContracts(day, facts) {
    var coins = 0;
    var steps = day.goals.map(function (goal) {
        var before = goal.have;
        var number = Number(facts[goal.kind]) || 0;
        goal.have = Math.min(goal.need, before + (goal.min > 0 ? (number >= goal.min ? 1 : 0) : number));
        if (before < goal.need && goalDone(goal))
            coins += goal.coins;
        return { id: goal.id, kind: goal.kind, need: goal.need, min: goal.min, coins: goal.coins, before: before, after: goal.have };
    });
    return { shot: { day: day.day, steps: steps }, coins: coins };
}
// «Игры»: the record of a game every player keeps (the last CONFIG.gamesKept ones). Pure data, no
// Nakama calls: npm test runs this file in node. Written by match.ts at the start and at the end of
// a game, read by RPC bc_games. Bots are not marked here either (concept/formats.md).
/** The list with this game added or replaced (same id), newest first, at most `keep` long. */
function putGame(list, record, keep) {
    return [record].concat(list.filter(function (g) { return g.id !== record.id; }))
        .sort(function (a, b) { return b.started - a.started; })
        .slice(0, keep);
}
/** Finished games whose result the player has not opened yet. */
function unseenGames(list) {
    return list.filter(function (g) { return g.ended > 0 && g.seen === false; }).length;
}
// Server bots (concept/tech.md «Боты»): they see only what a human in their seat would see —
// their own hand, packet / pile sizes, the claim, open minuses and the cards revealed so far.
function botLevelFor(ratings, fee) {
    var mean = ratings.length ? ratings.reduce(function (a, b) { return a + b; }, 0) / ratings.length : SKILL.initial;
    return BOT_RATING_CUTS.filter(function (cut) { return mean >= cut; }).length + PAID_FEES.indexOf(fee) + 1;
}
var BOT_STYLES = [
    { id: 'careful', suspicion: 0.3, padding: 0.12, pureBluff: 0.05, pileFear: 0.02 },
    { id: 'bold', suspicion: 0.22, padding: 0.45, pureBluff: 0.2, pileFear: 0.008 },
    { id: 'detective', suspicion: 0.42, padding: 0.25, pureBluff: 0.1, pileFear: 0.012 },
];
function botCounts(hand) {
    var counts = [];
    for (var r = 0; r < RANK_COUNT; r++)
        counts.push(0);
    for (var i = 0; i < hand.length; i++)
        counts[rankOf(hand[i])]++;
    return counts;
}
/** Cards to get rid of first: ranks with the most copies (they become a minus once the 4th arrives). */
function botJunk(hand, exclude, howMany, rng) {
    var counts = botCounts(hand);
    var pool = hand.filter(function (c) { return rankOf(c) !== exclude; });
    pool = shuffled(pool, rng);
    pool.sort(function (a, b) { return counts[rankOf(b)] - counts[rankOf(a)]; });
    return pool.slice(0, Math.max(0, Math.min(howMany, pool.length)));
}
// A check risks the entire pile. Prefer shedding dangerous sets and keeping an honest exit.
function tacticalMove(v, style, rng) {
    var counts = botCounts(v.hand);
    var rank = v.claim;
    if (v.phase === 'open') {
        rank = rankOf(botJunk(v.hand, -1, 1, rng)[0]);
    }
    else {
        var known = counts[rank] + botCounts(v.heldInPile)[rank];
        var minFalse = Math.max(0, v.packetSize - (4 - known)) / v.packetSize;
        var transfer = v.pileSize > v.packetSize;
        var risk = style.suspicion + (transfer ? 0.25 : -0.22) + 0.09 * (v.packetSize - 1)
            - style.pileFear * v.pileSize - (known === 3 ? 0.35 : 0);
        if (v.mandatory || !v.hand.length || known === 4 ||
            (counts[rank] === 0 && rng.next() < Math.max(minFalse, risk))) {
            return { kind: 'check', cards: [], rank: -1, pick: randInt(rng, v.packetSize) };
        }
    }
    var cards = v.hand.filter(function (c) { return rankOf(c) === rank; });
    var left = v.hand.length - cards.length;
    // Emptying the hand forces a check. Never finish on a pure bluff.
    var limit = Math.min(left - 1, 4 - cards.length);
    if (!cards.length && v.hand.length === 1) {
        return { kind: 'check', cards: [], rank: -1, pick: randInt(rng, v.packetSize) };
    }
    if (v.deckEmpty && left === 1 && cards.length >= 2 && v.pileSize < 4)
        limit = 1;
    if (limit > 0 && (!cards.length || rng.next() < 0.5 + style.padding)) {
        var extra = Math.min(limit, rng.next() < 0.65 ? 2 : 1);
        cards = cards.concat(botJunk(v.hand, rank, extra, rng));
    }
    return { kind: 'play', cards: shuffled(cards, rng), rank: rank, pick: -1 };
}
function botDecide(view, style, rng, level) {
    if (level === void 0) { level = 0; }
    if (level && rng.next() < BOT_TACTICAL_CHANCE[level])
        return tacticalMove(view, style, rng);
    var counts = botCounts(view.hand);
    if (view.phase === 'reply') {
        if (view.mandatory || view.hand.length === 0) {
            return { kind: 'check', cards: [], rank: -1, pick: randInt(rng, view.packetSize) };
        }
        // Copies of the claimed rank outside my hand; more claimed than that means a lie is in the packet.
        var possible = 4 - counts[view.claim];
        var sureLie = view.packetSize > possible ? (view.packetSize - possible) / view.packetSize : 0;
        var chance = style.suspicion + 0.7 * sureLie + 0.05 * (view.packetSize - 1) - style.pileFear * view.pileSize;
        if (counts[view.claim] === 0 && view.hand.length <= 2)
            chance += 0.15;
        chance = Math.max(0.05, Math.min(0.95, chance));
        if (rng.next() < chance) {
            return { kind: 'check', cards: [], rank: -1, pick: randInt(rng, view.packetSize) };
        }
        var honest = view.hand.filter(function (c) { return rankOf(c) === view.claim; });
        var cards = honest.slice();
        if (cards.length === 0 || rng.next() < style.padding) {
            var extra = 1 + (rng.next() < 0.35 ? 1 : 0);
            cards = cards.concat(botJunk(view.hand, view.claim, extra, rng));
        }
        if (cards.length === 0)
            cards = [view.hand[0]];
        return { kind: 'play', cards: cards, rank: view.claim, pick: -1 };
    }
    // Opening a round: dump the rank with the most copies (honest), sometimes padded or a pure bluff.
    var best = -1;
    for (var r = 0; r < RANK_COUNT; r++) {
        if (counts[r] > 0 && view.dead.indexOf(r) < 0 && (best < 0 || counts[r] > counts[best]))
            best = r;
    }
    if (best < 0)
        best = rankOf(view.hand[0]);
    var rank = best;
    var openCards = view.hand.filter(function (c) { return rankOf(c) === best; });
    if (rng.next() < style.pureBluff) {
        var alive = [];
        for (var q = view.minRank || 0; q < RANK_COUNT; q++)
            if (view.dead.indexOf(q) < 0 && counts[q] === 0)
                alive.push(q);
        if (alive.length > 0) {
            rank = alive[randInt(rng, alive.length)];
            openCards = botJunk(view.hand, -1, 1 + randInt(rng, 2), rng);
        }
    }
    else if (rng.next() < style.padding && openCards.length < view.hand.length) {
        openCards = openCards.concat(botJunk(view.hand, best, 1, rng));
    }
    return { kind: 'play', cards: openCards, rank: rank, pick: -1 };
}
/** Bot view of the current turn of a deal (no peeking at other hands or the deck). */
function botViewOf(deal, index) {
    return {
        heldInPile: (deal.playedBy[index] || []).slice(),
        deckEmpty: deal.deck.length === 0,
        hand: deal.players[index].hand.slice(),
        phase: deal.phase,
        claim: deal.rank,
        packetSize: deal.packet.length,
        pileSize: deal.pile.length,
        mandatory: deal.mandatory(),
        minRank: deal.minRank, dead: deal.dead(),
    };
}
/** Apply a bot decision for the current actor; falls back to the safest legal move. */
function botAct(deal, style, rng, level) {
    if (level === void 0) { level = 0; }
    var index = deal.actor;
    var d = botDecide(botViewOf(deal, index), style, rng, level);
    var err = d.kind === 'check' ? deal.check(index, d.pick) : deal.play(index, d.cards, d.rank);
    if (err === '')
        return;
    if (deal.phase === 'reply') {
        deal.check(index, 0);
    }
    else {
        var hand = deal.players[index].hand;
        deal.play(index, [hand[0]], rankOf(hand[0]));
    }
}
// Player progress (concept/economy.md): seasons, club prestige, experience and levels.
// Pure formulas only, no Nakama calls here: npm test runs this file in node. Numbers: PROGRESS in
// config.ts; storage, leaderboards and the RPC: leaders.ts.
/** The season running at this moment (before the first one starts: season 1). */
function seasonAt(nowMs) {
    if (nowMs < PROGRESS.firstSeasonEndMs)
        return { number: 1, endsAt: PROGRESS.firstSeasonEndMs };
    var offset = PROGRESS.seasonOffsetMs;
    var first = new Date(PROGRESS.firstSeasonEndMs + offset);
    var local = new Date(nowMs + offset);
    var year = local.getUTCFullYear();
    var month = local.getUTCMonth();
    var elapsed = (year - first.getUTCFullYear()) * 12 + month - first.getUTCMonth();
    return { number: 2 + elapsed, endsAt: Date.UTC(year, month + 1, 1) - offset };
}
/** Stored progress as of a season: prestige of an older season does not count any more. */
function progressFrom(value, season) {
    var v = value || {};
    return {
        cups: v.cups || {},
        xp: Number(v.xp || 0),
        prestige: Number(v.prestige || 0),
        season: season,
        seasonPrestige: Number(v.season || 0) === season ? Number(v.seasonPrestige || 0) : 0,
    };
}
/** Experience from `level` to the next one. */
function xpToNext(level) {
    return PROGRESS.levelBaseXp + PROGRESS.levelStepXp * (Math.min(level, PROGRESS.levelFlatFrom) - 1);
}
/** Last levels ask for lifetime prestige on top of the experience (it is not spent). */
function prestigeForLevel(level) {
    return PROGRESS.levelPrestige[level - (PROGRESS.maxLevel - PROGRESS.levelPrestige.length) - 1] || 0;
}
function levelOf(xp, prestige) {
    var level = 1;
    var rest = xp;
    while (level < PROGRESS.maxLevel && rest >= xpToNext(level) && prestige >= prestigeForLevel(level + 1)) {
        rest -= xpToNext(level);
        level++;
    }
    if (level >= PROGRESS.maxLevel)
        return { level: level, xp: 0, xpNeed: 0, prestigeNeed: 0 };
    return { level: level, xp: Math.min(rest, xpToNext(level)), xpNeed: xpToNext(level), prestigeNeed: prestigeForLevel(level + 1) };
}
/** Experience of a seat for a finished game by reasons: played to the end, place (not for the last
 *  one), liars caught by the player's own checks. */
function xpParts(placements, seat, caught) {
    var parts = [{ id: 'finish', xp: PROGRESS.xpFinish }];
    var last = placements.length > 1 && placements[placements.length - 1].indexOf(seat) >= 0;
    var place = placeOf(placements, seat);
    var forPlace = !last && place > 0 ? PROGRESS.xpPlaces[place - 1] || 0 : 0;
    if (forPlace > 0)
        parts.push({ id: 'place', xp: forPlace, place: place });
    var paid = Math.min(caught, PROGRESS.xpCaughtMax);
    if (paid > 0)
        parts.push({ id: 'caught', xp: paid * PROGRESS.xpCaught, count: paid });
    return parts;
}
function xpSum(parts) {
    return parts.reduce(function (sum, p) { return sum + p.xp; }, 0);
}
function xpForGame(placements, seat, caught) {
    return xpSum(xpParts(placements, seat, caught));
}
function progressPoint(p) {
    var l = levelOf(p.xp, p.prestige);
    return { level: l.level, xp: l.xp, xpNeed: l.xpNeed, prestigeNeed: l.prestigeNeed, prestige: p.prestige };
}
function progressShot(before, after, parts) {
    var to = progressPoint(after);
    return {
        v: 1, xp: after.xp - before.xp, prestige: after.prestige - before.prestige, parts: parts,
        before: progressPoint(before), after: to, max: to.level >= PROGRESS.maxLevel,
    };
}
/** Prestige per seat: prize places of the paid club only. Tied players share the points of the
 *  places they occupy; the entry fee is a small multiplier. */
function prestigeFor(placements, kind, fee, seats) {
    var points = {};
    var table = PROGRESS.prestige[seats] || [];
    var scale = kind === 'public' ? PROGRESS.prestigeFee[fee] || 0 : 0;
    var start = 0;
    for (var g = 0; g < placements.length; g++) {
        var group = placements[g];
        var pool = 0;
        for (var k = 0; k < group.length; k++)
            pool += table[start + k] || 0;
        for (var m = 0; m < group.length; m++)
            points[group[m]] = Math.round(pool * scale / group.length);
        start += group.length;
    }
    return points;
}
/** What the player lacks to pass the one right above: {place, need}; null at the top or off the table. */
function nextGoal(rows, mine) {
    if (!mine || mine.rank <= 1)
        return null;
    for (var i = 0; i < rows.length; i++) {
        if (rows[i].rank === mine.rank - 1)
            return { place: rows[i].rank, need: Math.max(1, rows[i].score - mine.score + 1) };
    }
    return null;
}
// Server-side data: wallet + chips leaderboard, player profile, recent opponents, companies,
// room codes, block list, active table. Only server code writes these (clients read via RPC).
/** Whether this game record is a finished, not forfeited, free public quick game. */
function countsAsCompleted(g) {
    return g.kind === 'public' && g.mode === 'quick' && !(g.fee > 0) && g.ended > 0 && !g.forfeit;
}
/** Migration for a profile saved before `completedGames` existed: the evidence is the kept
 *  «Игры» records (last CONFIG.gamesKept games), so no more than that many can be proven. A profile
 *  that was never saved starts at 0. Once saved by updateProfile the number is stored and final. */
function completedFromEvidence(nk, userId) {
    return Math.min(CONFIG.completedGamesCap, readGames(nk, userId).filter(countsAsCompleted).length);
}
function readObject(nk, userId, key) {
    var objects = nk.storageRead([{ collection: COLLECTION, key: key, userId: userId }]);
    if (!objects || objects.length === 0)
        return null;
    return { value: objects[0].value, version: objects[0].version };
}
function writeObject(nk, userId, key, value, version) {
    var req = {
        collection: COLLECTION, key: key, userId: userId, value: value, permissionRead: key === 'games' ? 0 : 1, permissionWrite: 0,
    };
    if (version !== undefined)
        req.version = version;
    nk.storageWrite([req]);
}
function hashString(text) {
    var h = 2166136261;
    for (var i = 0; i < text.length; i++) {
        h ^= text.charCodeAt(i);
        h = Math.imul(h, 16777619);
    }
    return h >>> 0;
}
function defaultAvatar(userId) {
    return hashString(userId) % AVATAR_COUNT;
}
function readProfile(nk, userId) {
    var obj = readObject(nk, userId, 'profile');
    var v = obj ? obj.value : {};
    var p = {
        visited: !!v.visited,
        lessonDone: !!v.lessonDone,
        respect: Number(v.respect || 0),
        avatar: v.avatar === undefined ? defaultAvatar(userId) : Number(v.avatar),
        named: !!v.named,
        completedGames: v.completedGames !== undefined
            ? Math.max(0, Math.min(CONFIG.completedGamesCap, Math.floor(Number(v.completedGames) || 0)))
            : obj ? completedFromEvidence(nk, userId) : 0,
    };
    if (typeof v.title === 'string')
        p.title = v.title;
    return p;
}
/** A game of this player ended in full: counts toward `completedGames` (capped). */
function addCompletedGame(nk, userId) {
    updateProfile(nk, userId, function (p) { p.completedGames = Math.min(CONFIG.completedGamesCap, p.completedGames + 1); });
}
/** Read-modify-write with optimistic locking (respect may arrive from several matches). False = not saved. */
function updateProfile(nk, userId, change) {
    for (var attempt = 0; attempt < 3; attempt++) {
        var obj = readObject(nk, userId, 'profile');
        var p = readProfile(nk, userId);
        change(p);
        try {
            writeObject(nk, userId, 'profile', p, obj ? obj.version : '*');
            return true;
        }
        catch (e) {
            // Version conflict: retry with the fresh object.
        }
    }
    return false;
}
function chipsOf(nk, userId) {
    var account = nk.accountGetId(userId);
    return Number((account.wallet || {})[WALLET_KEY] || 0);
}
function displayNameOf(nk, userId) {
    var account = nk.accountGetId(userId);
    return account.user.displayName || account.user.username;
}
/** Change chips and refresh the leaderboard. Throws when the wallet would go negative. */
function changeChips(nk, logger, userId, delta, reason, meta) {
    var changeset = {};
    changeset[WALLET_KEY] = delta;
    var metadata = { reason: reason };
    for (var k in meta)
        metadata[k] = meta[k];
    var result = nk.walletUpdate(userId, changeset, metadata, true);
    var balance = Number(result.updated[WALLET_KEY] || 0);
    writeChipsRecord(nk, userId, balance);
    logger.info('wallet change user=%s delta=%d balance=%d reason=%s', userId, delta, balance, reason);
    return balance;
}
function writeChipsRecord(nk, userId, balance) {
    var account = nk.accountGetId(userId);
    var name = account.user.displayName || account.user.username;
    nk.leaderboardRecordWrite(LEADERBOARD_CHIPS, userId, name, balance, 0, { avatar: readProfile(nk, userId).avatar }, "set" /* nkruntime.OverrideOperator.SET */);
}
function setActiveMatch(nk, userId, matchId) {
    writeObject(nk, userId, 'active', { matchId: matchId });
}
function clearActiveMatch(nk, userId, matchId) {
    var obj = readObject(nk, userId, 'active');
    if (obj && obj.value.matchId === matchId)
        writeObject(nk, userId, 'active', { matchId: '' });
}
function activeMatchOf(nk, userId) {
    var obj = readObject(nk, userId, 'active');
    return obj ? String(obj.value.matchId || '') : '';
}
function addRecent(nk, userId, others) {
    var obj = readObject(nk, userId, 'recent');
    var list = obj ? obj.value.players || [] : [];
    var ids = others.map(function (o) { return o.id; });
    list = others.concat(list.filter(function (r) { return ids.indexOf(r.id) < 0; })).slice(0, CONFIG.recentSize);
    writeObject(nk, userId, 'recent', { players: list });
}
function readRecent(nk, userId) {
    var obj = readObject(nk, userId, 'recent');
    return obj ? obj.value.players || [] : [];
}
function readGames(nk, userId) {
    var obj = readObject(nk, userId, 'games');
    return obj ? obj.value.games || [] : [];
}
/** Read-modify-write of the player's last games with optimistic locking: a player who left one table
 *  and sits at another gets writes from both. `change` returns null when there is nothing to write.
 *  Returns the list as stored, or null when every attempt met a newer version. */
function updateGames(nk, userId, change) {
    for (var attempt = 0; attempt < 5; attempt++) {
        var obj = readObject(nk, userId, 'games');
        var list = obj ? obj.value.games || [] : [];
        var next = change(list);
        if (next === null)
            return list;
        try {
            writeObject(nk, userId, 'games', { games: next }, obj ? obj.version : '*');
            return next;
        }
        catch (e) {
            // Version conflict: retry with the fresh object.
        }
    }
    return null;
}
/** Add or update a game in the player's last games. */
function saveGame(nk, logger, userId, record) {
    var saved = updateGames(nk, userId, function (list) { return putGame(list, record, CONFIG.gamesKept); });
    if (saved && !record.ended && record.kind === 'public' && record.mode === 'series') {
        var previous = saved.filter(function (g) { return g.id !== record.id && g.kind === 'public' && g.mode === 'series' && g.ended > 0; })[0];
        var gap = previous ? record.started - previous.ended : -1;
        logger.info('cup entry fee=%d previousGapMs=%d again10m=%d', record.fee, gap, gap >= 0 && gap <= 600000 ? 1 : 0);
    }
    if (saved === null)
        logger.error('games save_failed user=%s game=%s', userId, record.id);
}
/** Whether the prize of this game was already given to this user: the receipt object, kept apart from
 *  «Игры» (only the last CONFIG.gamesKept games), so an old game finished late still finds it. */
function prizeReceipted(nk, userId, gameId) {
    var objects = nk.storageRead([{ collection: PRIZE_RECEIPTS, key: gameId, userId: userId }]);
    return !!objects && objects.length > 0;
}
/** The prize, the finished record and the receipt in one transaction, so none exists without the others.
 *  The receipt is created only if absent (version '*'): two payments of one game can never both commit,
 *  however many games came since. True = paid now or before; false = nothing was written, try again later. */
function payAndSaveGame(nk, logger, userId, record, meta) {
    var problem = '';
    for (var attempt = 0; attempt < 5; attempt++) {
        var obj;
        try {
            if (prizeReceipted(nk, userId, record.id)) {
                logger.warn('wallet repeat_skipped user=%s game=%s', userId, record.id);
                return true;
            }
            obj = readObject(nk, userId, 'games');
        }
        catch (e) {
            problem = String(e); // Storage did not answer: nothing was written, read again.
            continue;
        }
        var list = obj ? obj.value.games || [] : [];
        // A finished record without a receipt: paid before receipts existed.
        if (list.some(function (g) { return g.id === record.id && g.ended > 0; })) {
            logger.warn('wallet repeat_skipped user=%s game=%s', userId, record.id);
            return true;
        }
        var changeset = {};
        changeset[WALLET_KEY] = record.coins;
        var metadata = { reason: 'table_prize', game: record.id };
        for (var k in meta)
            metadata[k] = meta[k];
        try {
            nk.multiUpdate([], [{
                    collection: COLLECTION, key: 'games', userId: userId, value: { games: putGame(list, record, CONFIG.gamesKept) },
                    permissionRead: 0, permissionWrite: 0, version: obj ? obj.version : '*',
                }, {
                    collection: PRIZE_RECEIPTS, key: record.id, userId: userId, value: { coins: record.coins, match: record.match },
                    permissionRead: 0, permissionWrite: 0, version: '*',
                }], [], [{ userId: userId, changeset: changeset, metadata: metadata }], true);
        }
        catch (e) {
            // A newer list, an existing receipt, or a lost answer of a commit: the next read tells which.
            problem = String(e);
            continue;
        }
        // Committed: what follows only reports it, and its failure must neither pay again nor stop the caller.
        try {
            var balance = chipsOf(nk, userId);
            logger.info('wallet change user=%s delta=%d balance=%d reason=table_prize', userId, record.coins, balance);
            writeChipsRecord(nk, userId, balance);
        }
        catch (e) {
            logger.error('wallet leaderboard_failed user=%s error=%s', userId, String(e));
        }
        return true;
    }
    logger.error('wallet prize_failed user=%s game=%s coins=%d error=%s', userId, record.id, record.coins, problem);
    return false;
}
/** Keep a prize the table could not pay, for settlePendingPrizes. Throws when storage refuses it. */
function parkPrize(nk, userId, record, meta) {
    nk.storageWrite([{
            collection: PRIZE_PENDING, key: record.id, userId: userId, value: { record: record, meta: meta },
            permissionRead: 0, permissionWrite: 0,
        }]);
}
/** Pay the prizes kept by parkPrize (any table, any mode); a repeat pays nothing (receipt). Never throws.
 *  Returns how many were settled now. */
function settlePendingPrizes(nk, logger, userId) {
    var objects;
    try {
        objects = nk.storageList(userId, PRIZE_PENDING, 100, '').objects || [];
    }
    catch (e) {
        logger.error('wallet pending_read_failed user=%s error=%s', userId, String(e));
        return 0;
    }
    var settled = 0;
    for (var i = 0; i < objects.length; i++) {
        var value = objects[i].value || {};
        var record = value.record;
        if (!record || !record.id)
            continue;
        if (!payAndSaveGame(nk, logger, userId, record, value.meta || {}))
            continue;
        settled++;
        logger.info('wallet pending_paid user=%s game=%s coins=%d', userId, record.id, record.coins);
        try {
            nk.storageDelete([{ collection: PRIZE_PENDING, key: objects[i].key, userId: userId }]);
        }
        catch (e) {
            logger.warn('wallet pending_delete_failed user=%s game=%s error=%s', userId, record.id, String(e));
        }
    }
    return settled;
}
/** The player opened the result of this game. Changes that one flag; an unknown id or a repeat writes
 *  nothing. Returns the results still waiting, -1 when the write failed. */
function markGameSeen(nk, userId, id) {
    var list = updateGames(nk, userId, function (games) {
        var found = games.filter(function (g) { return g.id === id && g.ended > 0 && g.seen === false; })[0];
        if (!found)
            return null;
        found.seen = true;
        return games;
    });
    return list === null ? -1 : unseenGames(list);
}
function readBlocked(nk, userId) {
    var obj = readObject(nk, userId, 'blocked');
    return obj ? obj.value.ids || [] : [];
}
function seenPlayer(req) {
    return { name: String(req.name || '').slice(0, 40), avatar: Math.floor(Number(req.avatar)) || 0 };
}
/** Puts a player on the caller's block list or takes them off. Versioned: two quick taps both count. */
function changeBlocked(nk, userId, target, seen) {
    for (var attempt = 0;; attempt++) {
        var obj = readObject(nk, userId, 'blocked');
        var old = obj ? obj.value.ids || [] : [];
        var known = obj ? obj.value.seen || {} : {};
        var ids = old.filter(function (id) { return id !== target; });
        if (seen)
            ids.push(target);
        ids = ids.slice(-200);
        var kept = {};
        ids.forEach(function (id) {
            var row = id === target ? seen : known[id];
            if (row)
                kept[id] = row;
        });
        try {
            writeObject(nk, userId, 'blocked', { ids: ids, seen: kept }, obj ? obj.version : '*');
            return;
        }
        catch (e) {
            if (attempt >= 2)
                throw e;
        }
    }
}
/** The caller's block list, the latest first. A player without an account is shown as they were seen. */
function blockedPlayers(nk, userId) {
    var obj = readObject(nk, userId, 'blocked');
    var ids = obj ? (obj.value.ids || []).slice().reverse() : [];
    var seen = obj ? obj.value.seen || {} : {};
    var names = {};
    var avatars = {};
    for (var i = 0; i < ids.length; i += 100) {
        var part = ids.slice(i, i + 100);
        nk.usersGetId(part).forEach(function (u) { names[u.userId] = u.displayName || u.username; });
        nk.storageRead(part.map(function (id) { return { collection: COLLECTION, key: 'profile', userId: id }; }))
            .forEach(function (row) { if (typeof row.value.avatar === 'number')
            avatars[row.userId] = row.value.avatar; });
    }
    return ids.map(function (id) {
        var was = seen[id] || { name: '', avatar: 0 };
        return { id: id, name: names[id] || was.name || 'Игрок', avatar: id in avatars ? avatars[id] : was.avatar };
    });
}
function newRoomCode() {
    var code = '';
    for (var i = 0; i < ROOM_CODE_LENGTH; i++) {
        code += ROOM_CODE_ALPHABET.charAt(Math.floor(Math.random() * ROOM_CODE_ALPHABET.length));
    }
    return code;
}
/** Room code → match id (system-owned, so codes are global). */
function roomMatchOf(nk, code) {
    var objects = nk.storageRead([{ collection: ROOM_CODES, key: code, userId: SYSTEM_USER }]);
    if (!objects || objects.length === 0)
        return '';
    var matchId = String(objects[0].value.matchId || '');
    if (matchId && nk.matchGet(matchId) === null)
        return '';
    return matchId;
}
function setRoomMatch(nk, code, matchId) {
    nk.storageWrite([{
            collection: ROOM_CODES, key: code, userId: SYSTEM_USER,
            value: { matchId: matchId }, permissionRead: 0, permissionWrite: 0,
        }]);
}
function clearRoomMatch(nk, code, matchId) {
    var row = nk.storageRead([{ collection: ROOM_CODES, key: code, userId: SYSTEM_USER }])[0];
    if (!row || row.value.matchId !== matchId || row.value.company)
        return;
    nk.storageDelete([{ collection: ROOM_CODES, key: code, userId: SYSTEM_USER, version: row.version }]);
}
/** Seed from a crypto source (uuid v4 uses the OS CSPRNG); logged per deal for disputes. */
function cryptoSeed(nk) {
    return parseInt(nk.uuidv4().replace(/-/g, '').slice(0, 8), 16) >>> 0;
}
// ---------------------------------------------------------------- live settings
/** Stored overrides of the live settings ({} when none or unreadable). */
function readTuningStored(nk) {
    var objects = nk.storageRead([{ collection: TUNING_COLLECTION, key: TUNING_KEY, userId: SYSTEM_USER }]);
    return objects && objects.length > 0 ? objects[0].value : {};
}
/** Only server code reads and writes it (permissions 0): clients never see it. */
function writeTuningStored(nk, overrides) {
    nk.storageWrite([{
            collection: TUNING_COLLECTION, key: TUNING_KEY, userId: SYSTEM_USER, value: overrides,
            permissionRead: 0, permissionWrite: 0,
        }]);
}
/** Puts an empty settings object in storage on the first start, so the Nakama console lists it for editing. */
function ensureTuningStored(nk, logger) {
    try {
        var objects = nk.storageRead([{ collection: TUNING_COLLECTION, key: TUNING_KEY, userId: SYSTEM_USER }]);
        if (!objects || objects.length === 0)
            writeTuningStored(nk, {});
    }
    catch (e) {
        logger.error('tuning ensure_failed error=%s', String(e));
    }
}
/** Live settings for a new table or an RPC: defaults, local.yml env, stored overrides. A value
 *  that does not fit is skipped and logged; a storage failure falls back to the defaults. */
function loadTuning(ctx, nk, logger) {
    var problems = [];
    var base = tuningBase(ctx.env, problems);
    var stored = {};
    try {
        stored = readTuningStored(nk);
    }
    catch (e) {
        logger.error('tuning read_failed error=%s', String(e));
    }
    var clean = cleanTuning(base, stored);
    problems = problems.concat(clean.dropped);
    if (problems.length > 0)
        logger.warn('tuning ignored keys=%s', problems.join(','));
    return { values: mergeTuning(base, clean.overrides), overrides: clean.overrides };
}
// Storage and money of «Контракты дня». Every change of a day goes with its chips in one nk.multiUpdate:
// the day object is version-checked, the game receipt is create-only, so whatever repeats or meets (two
// tables ending together, a double tap, a lost answer) counts a game once and pays a goal or a chest once.
function readContracts(nk, userId, keys) {
    var out = {};
    var objects = nk.storageRead(keys.filter(function (k) { return k !== ''; }).map(function (k) {
        return { collection: CONTRACTS, key: k, userId: userId };
    })) || [];
    for (var i = 0; i < objects.length; i++)
        out[objects[i].key] = { value: objects[i].value, version: objects[i].version };
    return out;
}
function contractWrite(userId, collection, key, value, version) {
    return { collection: collection, key: key, userId: userId, value: value, permissionRead: 0, permissionWrite: 0, version: version };
}
/** Writes and chips together or not at all; throws when something is newer than what was read. */
function commitContracts(nk, logger, userId, writes, coins, meta) {
    var changeset = {};
    changeset[WALLET_KEY] = coins;
    nk.multiUpdate([], writes, [], coins > 0 ? [{ userId: userId, changeset: changeset, metadata: meta }] : [], true);
    if (coins <= 0)
        return;
    // Committed: a failure of the report below must not look like a failure of the payment.
    try {
        var balance = chipsOf(nk, userId);
        logger.info('wallet change user=%s delta=%d balance=%d reason=%s', userId, coins, balance, meta.reason);
        writeChipsRecord(nk, userId, balance);
    }
    catch (e) {
        logger.error('wallet leaderboard_failed user=%s error=%s', userId, String(e));
    }
}
/** Days of the pointer whose chest may still wait: its `prev` and its `owed`. */
function owedDays(pointer) {
    if (!pointer)
        return [];
    var days = (pointer.owed || []).concat(pointer.prev ? [String(pointer.prev)] : []);
    return days.filter(function (d, i) { return !!d && days.indexOf(d) === i; });
}
/** The day `key` as stored, or a new one with the write that names it the player's newest (`pointer`). */
function dayOrNew(nk, userId, key, prices) {
    var got = readContracts(nk, userId, [key, 'latest']);
    if (got[key])
        return { day: got[key].value, version: got[key].version, writes: [] };
    var pointer = got['latest'] ? got['latest'].value : null;
    var last = null;
    var writes = [];
    if (pointer) {
        var waiting = owedDays(pointer).filter(function (d) { return d !== pointer.day; });
        var olds = readContracts(nk, userId, [pointer.day].concat(waiting));
        var before = olds[pointer.day];
        last = before ? before.value.goals.map(function (g) { return g.id; }) : [];
        // A game counted late may belong to a day before the newest one: the pointer never goes back.
        if (pointer.day < key) {
            // The new day pushes the old prev out of `prev`: a ready chest still shut there moves into `owed`.
            var owed = waiting.filter(function (d) {
                var old = olds[d];
                return !!old && contractsDone(old.value) && !old.value.chest.claimed;
            });
            var next = { day: key, prev: pointer.day };
            if (owed.length > 0)
                next.owed = owed;
            writes.push(contractWrite(userId, CONTRACTS, 'latest', next, got['latest'].version));
        }
    }
    else {
        writes.push(contractWrite(userId, CONTRACTS, 'latest', { day: key, prev: '' }, '*'));
    }
    // Freeze the offer on creation. Already shown days keep their original prices.
    prices = bonusPrices(prices, playerClubPercent(nk, userId));
    return { day: newContractDay(key, pickContracts(CONFIG.contracts, CONFIG.contractsFirstDay, userId, key, last), prices), version: '*', writes: writes };
}
/** Adds a finished game to the day it ended in and pays the goals it closed. Once per game: a repeat returns
 *  what the first time gave. The chest of a day already over opens by itself. null = nothing was written. */
function applyContracts(nk, logger, userId, gameId, ended, facts, prices) {
    var problem = '';
    for (var attempt = 0; attempt < 5; attempt++) {
        try {
            var receipt = nk.storageRead([{ collection: CONTRACT_RECEIPTS, key: gameId, userId: userId }]);
            if (receipt && receipt.length > 0)
                return receipt[0].value.shot;
            var key = contractDayOf(ended);
            var found = dayOrNew(nk, userId, key, prices);
            var day = found.day;
            var played = playContracts(day, facts);
            var coins = played.coins;
            var chest = contractsDone(day) && !day.chest.claimed && key < contractDayOf(Date.now()) ? day.chest.coins : 0;
            if (chest > 0)
                day.chest.claimed = true;
            if (found.version !== '*')
                day.rev++;
            var completed = played.shot.steps.filter(function (step) { return step.before < step.need && step.after >= step.need; });
            commitContracts(nk, logger, userId, found.writes.concat(passWrites(nk, userId, ended, completed.length * 2), [
                contractWrite(userId, CONTRACTS, key, day, found.version),
                contractWrite(userId, CONTRACT_RECEIPTS, gameId, { shot: played.shot, coins: coins, chest: chest }, '*'),
            ]), coins + chest, { reason: 'contracts', game: gameId, day: key, chest: chest });
            logger.info('contracts game user=%s game=%s day=%s coins=%d chest=%d done=%s', userId, gameId, key, coins, chest, String(contractsDone(day)));
            if (found.writes.length > 0) {
                try {
                    claimDayBefore(nk, logger, userId); // This game began a new day before the lobby did.
                }
                catch (e) {
                    logger.warn('contracts day_before_failed user=%s error=%s', userId, String(e)); // The lobby asks again.
                }
            }
            return played.shot;
        }
        catch (e) {
            problem = String(e); // A newer day, an existing receipt or a lost answer: the next read tells which.
        }
    }
    logger.error('contracts game_failed user=%s game=%s error=%s', userId, gameId, problem);
    return null;
}
/** Opens the chest of a stored day; `coins` 0 = it was open. null = storage failed, or the goals are not done. */
function claimChest(nk, logger, userId, key) {
    var problem = '';
    for (var attempt = 0; attempt < 5; attempt++) {
        try {
            var got = readContracts(nk, userId, [key])[key];
            if (!got)
                return null;
            var day = got.value;
            if (!contractsDone(day))
                return null;
            if (day.chest.claimed)
                return { day: day, coins: 0 };
            day.chest.claimed = true;
            day.rev++;
            commitContracts(nk, logger, userId, [contractWrite(userId, CONTRACTS, key, day, got.version)], day.chest.coins, { reason: 'contracts_chest', day: key });
            logger.info('contracts chest user=%s day=%s coins=%d', userId, key, day.chest.coins);
            return { day: day, coins: day.chest.coins };
        }
        catch (e) {
            problem = String(e);
        }
    }
    logger.error('contracts chest_failed user=%s day=%s error=%s', userId, key, problem);
    return null;
}
/** Days before the player's newest one (its `prev` and every `owed` one) that ended with the chest ready and
 *  shut: give them. A failed one stays owed for the next call. Returns the chips. */
function claimDayBefore(nk, logger, userId) {
    var latest = readContracts(nk, userId, ['latest'])['latest'];
    var days = latest ? owedDays(latest.value).filter(function (d) { return d !== latest.value.day; }) : [];
    if (days.length === 0)
        return 0;
    var olds = readContracts(nk, userId, days);
    var coins = 0;
    for (var i = 0; i < days.length; i++) {
        var old = olds[days[i]];
        if (!old || !contractsDone(old.value) || old.value.chest.claimed)
            continue;
        var claim = claimChest(nk, logger, userId, days[i]);
        if (claim)
            coins += claim.coins;
    }
    return coins;
}
/** Today's goals, made on the first call of the day. A chest left ready on the day before is given at once. */
function openContracts(nk, logger, userId, now, prices) {
    var key = contractDayOf(now);
    var problem = '';
    for (var attempt = 0; attempt < 5; attempt++) {
        try {
            var found = dayOrNew(nk, userId, key, prices);
            if (found.version === '*') {
                commitContracts(nk, logger, userId, found.writes.concat([contractWrite(userId, CONTRACTS, key, found.day, '*')]), 0, {});
                logger.info('contracts day user=%s day=%s goals=%s', userId, key, found.day.goals.map(function (g) { return g.id; }).join(','));
            }
            return { today: found.day, late: claimDayBefore(nk, logger, userId) };
        }
        catch (e) {
            problem = String(e);
        }
    }
    logger.error('contracts open_failed user=%s error=%s', userId, problem);
    return null;
}
function parkContracts(nk, logger, userId, gameId, ended, facts) {
    try {
        nk.storageWrite([{ collection: CONTRACT_PENDING, key: gameId, userId: userId, value: { facts: facts, ended: ended }, permissionRead: 0, permissionWrite: 0 }]);
        return true;
    }
    catch (e) {
        logger.error('contracts park_failed user=%s game=%s error=%s', userId, gameId, String(e));
        return false;
    }
}
function dropParkedContracts(nk, logger, userId, gameId) {
    try {
        nk.storageDelete([{ collection: CONTRACT_PENDING, key: gameId, userId: userId }]);
    }
    catch (e) {
        logger.warn('contracts unpark_failed user=%s game=%s error=%s', userId, gameId, String(e));
    }
}
/** Count the games kept by parkContracts, by the day they ended in. Never throws. */
function settlePendingContracts(nk, logger, userId, cfg) {
    var objects = [];
    try {
        objects = nk.storageList(userId, CONTRACT_PENDING, 100, '').objects || [];
    }
    catch (e) {
        logger.error('contracts pending_read_failed user=%s error=%s', userId, String(e));
    }
    for (var i = 0; i < objects.length; i++) {
        var value = objects[i].value || {};
        if (!value.facts || !value.ended)
            continue;
        if (applyContracts(nk, logger, userId, objects[i].key, Number(value.ended), value.facts, contractPrices(cfg))) {
            dropParkedContracts(nk, logger, userId, objects[i].key);
        }
    }
}
/** «Игры» with what each finished game gave: a record written before its contracts were counted takes it
 *  from the receipt. */
function withContracts(nk, logger, userId, games) {
    var bare = games.filter(function (g) { return countsForContracts(g) && !(g.extra && g.extra.contracts); });
    if (bare.length === 0)
        return games;
    try {
        var shots = {};
        nk.storageRead(bare.map(function (g) { return { collection: CONTRACT_RECEIPTS, key: g.id, userId: userId }; }))
            .forEach(function (o) { shots[o.key] = o.value.shot; });
        bare.forEach(function (g) {
            if (!shots[g.id])
                return;
            g.extra = g.extra || {};
            g.extra.contracts = shots[g.id];
        });
    }
    catch (e) {
        logger.warn('contracts receipts_read_failed user=%s error=%s', userId, String(e));
    }
    return games;
}
function countsForContracts(g) {
    return g.kind === 'public' && g.mode === 'quick' && !(g.fee > 0) && g.ended > 0;
}
// «Подарок клуба»: one envelope per UTC day, seven in a cycle; only a confirmed claim moves the player on,
// missed days add nothing. Pure functions (no Nakama): the state, the view, the check of a claim.
// Storage and money: club_gift_store.ts. The day comes from the server clock only.
var CLUB_GIFT_VERSION = 1;
var CLUB_GIFT_DAY = /^\d{4}-\d{2}-\d{2}$/;
function newGiftState() {
    return { version: CLUB_GIFT_VERSION, total: 0, lastDay: '', lastAmount: 0, lastScheduleId: '' };
}
function isWhole(n, min) {
    return typeof n === 'number' && isFinite(n) && n % 1 === 0 && n >= min && n <= 9007199254740991;
}
/** The stored value checked field by field; null = damaged (never read as a fresh start). */
function giftStateOf(value) {
    if (!value || typeof value !== 'object')
        return null;
    if (value.version !== CLUB_GIFT_VERSION || !isWhole(value.total, 0) || !isWhole(value.lastAmount, 0))
        return null;
    if (typeof value.lastDay !== 'string' || typeof value.lastScheduleId !== 'string')
        return null;
    if (value.total === 0) {
        if (value.lastDay !== '' || value.lastAmount !== 0 || value.lastScheduleId !== '')
            return null;
    }
    else {
        if (!CLUB_GIFT_DAY.test(value.lastDay) || !value.lastAmount || !value.lastScheduleId)
            return null;
        var start = contractDayStart(value.lastDay);
        if (!isFinite(start) || contractDayOf(start) !== value.lastDay)
            return null;
    }
    var stored = { version: value.version, total: value.total, lastDay: value.lastDay, lastAmount: value.lastAmount, lastScheduleId: value.lastScheduleId };
    if (isWhole(value.lastBonus, 1))
        stored.lastBonus = value.lastBonus;
    return stored;
}
/** Seven chip rewards, each a whole positive amount. */
function giftScheduleValid(schedule) {
    if (!schedule || typeof schedule.id !== 'string' || schedule.id === '' || !(schedule.rewards instanceof Array))
        return false;
    if (schedule.rewards.length !== CLUB_GIFT_CYCLE)
        return false;
    return schedule.rewards.every(function (r) { return r && r.kind === 'chips' && isWhole(r.amount, 1); });
}
function giftClaimedOn(state, day) {
    return state.total > 0 && state.lastDay === day;
}
/** What the player sees now. null = the stored day is after today (the server clock went back). */
function giftView(state, nowMs, schedule) {
    var day = contractDayOf(nowMs);
    if (state.lastDay > day)
        return null;
    var claimed = giftClaimedOn(state, day);
    var slot = claimed ? (state.total - 1) % CLUB_GIFT_CYCLE + 1 : state.total % CLUB_GIFT_CYCLE + 1;
    return {
        bonus: claimed ? (state.lastBonus || 0) : schedule.bonus || 0,
        day: day, serverNowMs: nowMs, nextUtcMs: contractDayStart(day) + DAY_MS, scheduleId: schedule.id,
        rewards: schedule.rewards.map(function (r) { return { kind: r.kind, amount: r.amount }; }),
        total: state.total, slot: slot, claimed: claimed,
        amount: claimed ? state.lastAmount : schedule.rewards[slot - 1].amount,
    };
}
/** The payload of bc_club_gift_claim, or null when a field is missing or of a wrong type. */
function giftClaimOf(payload) {
    if (!payload || typeof payload !== 'object')
        return null;
    if (typeof payload.day !== 'string' || !CLUB_GIFT_DAY.test(payload.day))
        return null;
    if (typeof payload.scheduleId !== 'string' || payload.scheduleId === '')
        return null;
    if (!isWhole(payload.expectedTotal, 0))
        return null;
    return { day: payload.day, scheduleId: payload.scheduleId, expectedTotal: payload.expectedTotal };
}
function giftDecision(error) {
    return { error: error, repeat: false, amount: 0, slot: 0, next: null };
}
/** Checks a claim against the stored state, in this order: the clock, the day the player saw, a claim made
 *  today already (a repeat, nothing more to pay), the catalogue, the count the player saw. Errors:
 *  busy (stored day after today), old_day, stale. */
function decideGift(state, claim, nowMs, schedule) {
    var day = contractDayOf(nowMs);
    if (state.lastDay > day)
        return giftDecision('busy');
    if (claim.day !== day)
        return giftDecision('old_day');
    if (giftClaimedOn(state, day)) {
        return { error: '', repeat: true, amount: state.lastAmount, slot: (state.total - 1) % CLUB_GIFT_CYCLE + 1, next: null };
    }
    if (claim.scheduleId !== schedule.id || claim.expectedTotal !== state.total)
        return giftDecision('stale');
    var slot = state.total % CLUB_GIFT_CYCLE + 1;
    var amount = schedule.rewards[slot - 1].amount;
    return {
        error: '', repeat: false, amount: amount, slot: slot,
        next: { version: CLUB_GIFT_VERSION, total: state.total + 1, lastDay: day, lastAmount: amount, lastScheduleId: schedule.id, lastBonus: schedule.bonus },
    };
}
// Storage and money of «Подарок клуба»: one object per player, written with its chips in one nk.multiUpdate,
// version-checked ('*' when new). A conflict reads again and checks the claim again, so two sessions, a double
// tap or a lost answer pay one envelope; a day change between attempts ends in old_day, never in tomorrow's.
/** The player's object; a missing one is the start. null = unreadable or damaged (busy, never a new cycle). */
function readGift(nk, logger, userId) {
    var objects;
    try {
        objects = nk.storageRead([{ collection: COLLECTION, key: CLUB_GIFT_KEY, userId: userId }]) || [];
    }
    catch (e) {
        logger.error('club_gift read_failed user=%s error=%s', userId, String(e));
        return null;
    }
    if (objects.length === 0)
        return { state: newGiftState(), version: '*' };
    var state = giftStateOf(objects[0].value);
    if (!state) {
        logger.error('club_gift damaged user=%s', userId);
        return null;
    }
    return { state: state, version: objects[0].version };
}
/** The state and the chips together or not at all; throws when the object changed since it was read. */
function commitGift(nk, logger, userId, next, version, slot) {
    var changeset = {};
    changeset[WALLET_KEY] = next.lastAmount;
    nk.multiUpdate([], [{
            collection: COLLECTION, key: CLUB_GIFT_KEY, userId: userId, value: next, permissionRead: 0, permissionWrite: 0, version: version,
        }], [], [{ userId: userId, changeset: changeset, metadata: { reason: 'club_gift', day: next.lastDay, slot: slot, scheduleId: next.lastScheduleId } }], true);
    // Committed: a failure of the report below must not look like a failure of the payment.
    try {
        var balance = chipsOf(nk, userId);
        logger.info('wallet change user=%s delta=%d balance=%d reason=club_gift', userId, next.lastAmount, balance);
        writeChipsRecord(nk, userId, balance);
    }
    catch (e) {
        logger.error('wallet leaderboard_failed user=%s error=%s', userId, String(e));
    }
}
function giftFailed(error) {
    return { error: error, view: null, credited: 0 };
}
/** Today's envelope for the claim the player saw. Errors: busy, old_day, stale. */
function claimGift(nk, logger, userId, claim, schedule) {
    var problem = '';
    for (var attempt = 0; attempt < CLUB_GIFT_ATTEMPTS; attempt++) {
        var now = Date.now();
        var got = readGift(nk, logger, userId);
        if (!got)
            return giftFailed('busy');
        var decision = decideGift(got.state, claim, now, schedule);
        if (decision.error === 'busy')
            logger.error('club_gift future_day user=%s stored=%s', userId, got.state.lastDay);
        if (decision.error) {
            logger.info('club_gift refused user=%s error=%s', userId, decision.error);
            return giftFailed(decision.error);
        }
        if (decision.repeat || !decision.next)
            return { error: '', view: giftView(got.state, now, schedule), credited: 0 };
        try {
            commitGift(nk, logger, userId, decision.next, got.version, decision.slot);
        }
        catch (e) {
            problem = String(e); // A newer object, a refusal or a lost answer: the next read tells which.
            continue;
        }
        logger.info('club_gift claim user=%s day=%s slot=%d amount=%d total=%d', userId, decision.next.lastDay, decision.slot, decision.amount, decision.next.total);
        return { error: '', view: giftView(decision.next, now, schedule), credited: decision.amount };
    }
    logger.error('club_gift claim_failed user=%s error=%s', userId, problem);
    return giftFailed('busy');
}
// Season prizes. The result, wallet change and optional temporary title share a single transaction.
var KING_TITLE = 'season_king';
var SEASON_TICKETS = 'season_tickets';
function prizeTournament(state, s) {
    return state.kind === 'public' && state.mode === 'series' && state.fee > 0 && s.human && !s.forfeit;
}
// Called inside the versioned game-id journal write. A retry cannot add another tournament.
function countTournament(writes, form, id, ended, points) {
    var season = seasonAt(ended);
    if (season.number < PROGRESS.prizeFirstSeason || Date.now() >= season.endsAt + PROGRESS.prizeGraceMs)
        return;
    var qualified = form.paid >= PROGRESS.prizeMinTournaments && form.points > 0;
    form.paid = (form.paid || 0) + 1;
    form.points = (form.points || 0) + points;
    if (points)
        form.reached = Math.max(form.reached || 0, ended);
    writes.push({ collection: COLLECTION, key: 'season_summary_' + season.number, userId: id,
        value: { season: season.number, paid: form.paid, points: form.points }, permissionRead: 0, permissionWrite: 0 });
    if (form.paid < PROGRESS.prizeMinTournaments || !form.points || (qualified && !points))
        return;
    writes.push({ collection: 'season_field_' + season.number, key: 'score', userId: id,
        value: { points: form.points, reached: form.reached }, permissionRead: 0, permissionWrite: 0 });
    if (!qualified)
        writes.push({ collection: SEASON_TICKETS, userId: id, key: String(season.number),
            value: { due: season.endsAt + PROGRESS.prizeGraceMs }, version: '*', permissionRead: 0, permissionWrite: 0 });
}
function prizeField(nk, number, freeze) {
    var key = 'season_final_' + number;
    var saved = freeze && readObject(nk, SYSTEM_USER, key);
    if (saved)
        return saved.value.rows;
    var rows = [], cursor = '';
    do {
        var page = nk.storageList(undefined, 'season_field_' + number, 100, cursor);
        (page.objects || []).forEach(function (obj) {
            rows.push({ id: obj.userId, points: obj.value.points, reached: obj.value.reached });
        });
        cursor = page.cursor || '';
    } while (cursor);
    rows.sort(function (a, b) {
        return b.points - a.points || a.reached - b.reached || (a.id < b.id ? -1 : a.id === b.id ? 0 : 1);
    });
    if (freeze) {
        try {
            nk.storageWrite([{ collection: COLLECTION, userId: SYSTEM_USER, key: key, value: { rows: rows },
                    version: '*', permissionRead: 0, permissionWrite: 0 }]);
        }
        catch (e) {
            var winner = readObject(nk, SYSTEM_USER, key);
            if (!winner)
                throw e;
            return winner.value.rows;
        }
    }
    return rows;
}
function seasonStanding(rows, id, number) {
    var i = 0;
    while (i < rows.length && rows[i].id !== id)
        i++;
    if (i === rows.length)
        return null;
    var first = i;
    while (first > 0 && rows[first - 1].points === rows[i].points)
        first--;
    var result = { season: number, rank: i + 1, total: rows.length, top: 0, chips: 0, king: i === 0, need: 0, target: 0 };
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
function seasonHistory(nk, id, current) {
    var requests = [];
    for (var n = current - 1; n >= Math.max(PROGRESS.prizeFirstSeason, current - 12); n--) {
        requests.push({ collection: COLLECTION, key: 'season_summary_' + n, userId: id }, { collection: COLLECTION, key: 'season_paid_' + n, userId: id });
    }
    if (!requests.length)
        return [];
    var fields = {};
    nk.storageRead(requests).forEach(function (o) { fields[o.key] = o.value; });
    var rows = [];
    for (var i = 0; i < requests.length; i += 2) {
        var summary = fields[requests[i].key], paid = fields[requests[i + 1].key];
        if (!summary && !paid)
            continue;
        rows.push({ season: (summary || paid).season, games: summary ? summary.paid : 0,
            points: summary ? summary.points : 0, rank: paid ? paid.rank : 0, total: paid ? paid.total : 0,
            top: paid ? paid.top : 0, chips: paid ? paid.chips : 0, king: !!(paid && paid.king),
            pending: !paid && summary.paid >= PROGRESS.prizeMinTournaments && summary.points > 0 });
    }
    return rows;
}
function seasonForecast(nk, id, season) {
    var form = readObject(nk, id, 'form_s' + season.number);
    var paid = form ? form.value.paid || 0 : 0;
    var qualified = paid >= PROGRESS.prizeMinTournaments && form && form.value.points > 0;
    return { history: seasonHistory(nk, id, season.number), season: season.number, starts: PROGRESS.prizeFirstSeason, paid: paid, required: PROGRESS.prizeMinTournaments,
        tiers: PROGRESS.prizeTiers, standing: qualified ? seasonStanding(prizeField(nk, season.number, false), id, season.number) : null };
}
function ownsSeasonTitle(nk, id) {
    var previous = seasonAt(Date.now()).number - 1;
    if (previous < PROGRESS.prizeFirstSeason)
        return false;
    var receipt = readObject(nk, id, 'season_paid_' + previous);
    return !!receipt && receipt.value.king === true;
}
function commitSeason(nk, logger, id, key, result, dev) {
    var chips = {};
    chips[WALLET_KEY] = result.chips;
    nk.multiUpdate([], [{ collection: COLLECTION, key: key, userId: id, version: '*',
            permissionRead: 0, permissionWrite: 0, value: result }], [], result.chips ? [{ userId: id,
            changeset: chips, metadata: { reason: dev ? 'dev_season' : 'season_prize', season: result.season } }] : [], true);
    if (result.chips) {
        try {
            writeChipsRecord(nk, id, chipsOf(nk, id));
        }
        catch (e) {
            logger.warn('season balance board delayed user=%s error=%s', id, String(e));
        }
    }
}
// Issue at most one envelope per login. The ticket is removed only when the client acknowledges it.
function settleSeason(nk, logger, id) {
    var now = Date.now();
    if (seasonAt(now).number <= PROGRESS.prizeFirstSeason)
        return null;
    try {
        var tickets = nk.storageList(id, SEASON_TICKETS, 100, '').objects || [];
        tickets.sort(function (a, b) { return Number(a.key) - Number(b.key); });
        for (var i = 0; i < tickets.length; i++) {
            var t = tickets[i], number = Number(t.key);
            if (now < t.value.due || number >= seasonAt(now).number)
                continue;
            var key = 'season_paid_' + number;
            var saved = readObject(nk, id, key);
            if (saved)
                return saved.value;
            var result = seasonStanding(prizeField(nk, number, true), id, number);
            if (!result)
                throw new Error('season entrant missing');
            commitSeason(nk, logger, id, key, result, false);
            return result;
        }
    }
    catch (e) {
        logger.warn('season settlement deferred user=%s error=%s', id, String(e));
    }
    return null;
}
var rpcSeasonSeen = function (ctx, logger, nk, payload) {
    var number = Number(parse(payload).season);
    var id = ctx.userId;
    if (!readObject(nk, id, 'season_paid_' + number))
        return fail('unknown_season');
    nk.storageDelete([{ collection: SEASON_TICKETS, key: String(number), userId: id }]);
    return ok({});
};
// Player progress in Nakama: the stored totals, the club leaderboards and RPC bc_leaders.
// Formulas: progress.ts. Boards: `prestige_s<N>` (one per season), `prestige_all`, `chips`.
// Prestige records hold the player's running total (BEST), so a missed write heals with the next one.
function seasonBoardId(season) {
    return LEADERBOARD_SEASON + season;
}
function createBoard(nk, id) {
    nk.leaderboardCreate(id, true, "descending" /* nkruntime.SortOrder.DESCENDING */, "set" /* nkruntime.Operator.SET */, null, {}, true);
}
/** Boards that live through a server start; the season board also appears on its first use
 *  (a season may start while the server runs; creating an existing board does nothing). */
function ensureBoards(nk) {
    createBoard(nk, LEADERBOARD_CHIPS);
    createBoard(nk, LEADERBOARD_PRESTIGE);
    createBoard(nk, seasonBoardId(seasonAt(Date.now()).number));
}
function readProgress(nk, userId) {
    var obj = readObject(nk, userId, PROGRESS_KEY);
    return progressFrom(obj ? obj.value : null, seasonAt(Date.now()).number);
}
function playerClubPercent(nk, userId) {
    var progress = readProgress(nk, userId);
    return clubPercent(levelOf(progress.xp, progress.prestige).level);
}
function rewardKey(item) {
    return item.kind + ':' + item.id;
}
/** The stored object → box. An inventory from before `unseen` existed is known to its owner: nothing is announced again. */
function rewardsBox(value) {
    var v = value || {};
    // Freeze the legacy title before granting anything. Viewing a reward never equips it.
    var items = (v.items || []).slice();
    var unseen = (v.unseen || []).slice();
    var previous = items.filter(function (item) { return unseen.indexOf(rewardKey(item)) < 0; });
    return { items: items, unseen: unseen, defaultTitle: typeof v.defaultTitle === 'string' ? v.defaultTitle : eldestTitle(previous) };
}
/** Reconcile permanent items on profile refresh, including releases that add earlier rewards.
 * Save the original grant level so retiring or moving a definition never revokes ownership.
 * A new item and its «not shown yet» are one write; showing it is confirmed by markRewardsSeen. null = not readable now. */
function grantRewards(nk, logger, userId, level) {
    for (var attempt = 0; attempt < PROGRESS.writeAttempts; attempt++) {
        try {
            var obj = readObject(nk, userId, LEVEL_ITEMS_KEY);
            var box = rewardsBox(obj && obj.value);
            var before = box.items.length;
            var known = {};
            box.items.forEach(function (item) { known[rewardKey(item)] = true; });
            LEVEL_REWARDS.forEach(function (item) {
                var id = rewardKey(item);
                if (isCounted(item) || known[id] || !item.kind || !item.id || item.level < 1 || item.level > level || item.level % 1 !== 0)
                    return;
                known[id] = true;
                box.items.push(item);
                box.unseen.push(id);
            });
            if (box.items.length !== before) {
                writeObject(nk, userId, LEVEL_ITEMS_KEY, box, obj ? obj.version : '*');
                logger.info('progress items_granted user=%s count=%d unseen=%d', userId, box.items.length - before, box.unseen.length);
            }
            return box;
        }
        catch (e) {
            if (attempt + 1 === PROGRESS.writeAttempts)
                logger.error('progress items_failed user=%s error=%s', userId, String(e));
        }
    }
    return null;
}
function levelRewards(nk, logger, userId, level) {
    var box = grantRewards(nk, logger, userId, level);
    return box && box.items;
}
/** These items were on the player's screen. Only the named ones leave `unseen`: what another device or a later
 *  release granted meanwhile keeps waiting. A repeat changes nothing. Returns what still waits, null = not saved. */
function markRewardsSeen(nk, logger, userId, keys) {
    for (var attempt = 0; attempt < PROGRESS.writeAttempts; attempt++) {
        try {
            var obj = readObject(nk, userId, LEVEL_ITEMS_KEY);
            if (!obj)
                return [];
            var box = rewardsBox(obj.value);
            var left = box.unseen.filter(function (key) { return keys.indexOf(key) < 0; });
            if (left.length === box.unseen.length)
                return left;
            box.unseen = left;
            writeObject(nk, userId, LEVEL_ITEMS_KEY, box, obj.version);
            return left;
        }
        catch (e) {
            if (attempt + 1 === PROGRESS.writeAttempts)
                logger.error('progress seen_failed user=%s error=%s', userId, String(e));
        }
    }
    return null;
}
/** The eldest title among these items, '' when there is none. */
function eldestTitle(items) {
    var best = null;
    items.forEach(function (item) { if (item.kind === 'title' && (!best || item.level > best.level))
        best = item; });
    return best ? best.id : '';
}
/** The explicit choice wins, including an intentionally empty title. */
function shownTitle(profile, box) {
    return profile.title !== undefined ? profile.title : (box ? box.defaultTitle : '');
}
/** Adds a finished game to the player's totals, once per game; prestige also goes to the leaderboards.
 *  Returns what the game gave, taken from the write that was really kept (a repeat returns the same);
 *  null = nothing is known to be written, or an old receipt: tell the player nothing. */
function awardProgress(nk, logger, seat, parts, prestige, gameId, endedAt) {
    return applyProgress(nk, logger, seat, parts, prestige, gameId, endedAt).shot;
}
// Signed end timestamps by game id. Late losses can split a previously reported streak.
// Always publish the current season snapshot, including on retries of old receipts.
function publishForm(nk, seat, game, ended, won, tournamentPoints) {
    var season = seasonAt(ended).number;
    var key = 'form_s' + season;
    for (var attempt = 0; attempt < PROGRESS.writeAttempts; attempt++) {
        var obj = readObject(nk, seat.id, key);
        var games = obj ? obj.value.games : {};
        if (!games[game]) {
            games[game] = won ? ended : -ended;
            try {
                var form = obj ? obj.value : {};
                form.games = games;
                var writes = [{ collection: COLLECTION, key: key, userId: seat.id, value: form,
                        version: obj ? obj.version : '*', permissionRead: 0, permissionWrite: 0 }];
                if (tournamentPoints !== undefined)
                    countTournament(writes, form, seat.id, ended, tournamentPoints);
                // Same versioned transaction as the game marker, including for forfeits and retries.
                if (seat.comparisons && seat.comparisons.length)
                    writes.push(skillWrite(nk, seat.id, seat.comparisons));
                nk.storageWrite(writes);
            }
            catch (e) {
                if (attempt + 1 === PROGRESS.writeAttempts)
                    throw e;
                continue;
            }
        }
        var ids = Object.keys(games).sort(function (a, b) {
            return Math.abs(games[a]) - Math.abs(games[b]) || (a < b ? -1 : a === b ? 0 : 1);
        });
        var wins = 0, run = 0, best = 0;
        ids.forEach(function (id) {
            if (games[id] > 0) {
                wins++;
                run++;
            }
            else
                run = 0;
            best = Math.max(best, run);
        });
        if (best) {
            createBoard(nk, 'streak_s' + season);
            nk.leaderboardRecordWrite('streak_s' + season, seat.id, seat.name, best, 0, { avatar: seat.avatar });
        }
        if (ids.length >= PROGRESS.masteryGames) {
            createBoard(nk, 'mastery_s' + season);
            nk.leaderboardRecordWrite('mastery_s' + season, seat.id, seat.name, Math.round(10000 * wins / ids.length), 0, { avatar: seat.avatar });
        }
        // A concurrent writer might have published before our older write.
        var latest = readObject(nk, seat.id, key);
        if (latest && Object.keys(latest.value.games).length === ids.length)
            return;
    }
    throw new Error('form_write_conflict');
}
function applyProgress(nk, logger, seat, parts, prestige, gameId, endedAt, won, tournament, cupFee) {
    var result = parts.length || prestige || won === undefined
        ? applyTotals(nk, logger, seat, parts, prestige, gameId, endedAt, won ? cupFee : undefined, won !== undefined)
        : { saved: true, boards: true, shot: null };
    if (won !== undefined) {
        try {
            publishForm(nk, seat, gameId, endedAt, won, tournament ? prestige : undefined);
        }
        catch (e) {
            result.boards = false;
            logger.error('form failed game=%s user=%s error=%s', gameId, seat.id, String(e));
        }
    }
    return result;
}
function cupRank(nk, season, id) {
    try {
        var mine = nk.leaderboardRecordsList(seasonBoardId(season), [id], 1).ownerRecords || [];
        return mine.length ? Number(mine[0].rank) : 0;
    }
    catch (_) {
        return 0;
    }
}
function applyTotals(nk, logger, seat, parts, prestige, gameId, endedAt, cupFee, publicGame) {
    if (publicGame === void 0) { publicGame = false; }
    var xp = xpSum(parts);
    // Always the season the game ended in: a receipt of a late game names the newer season of the totals.
    var season = seasonAt(endedAt).number;
    var receipt = { collection: PROGRESS_RECEIPTS, key: gameId, userId: seat.id };
    var total = null;
    var repeat = false;
    var error = '';
    // One read more than writes: the answer of the last write may be lost too.
    for (var attempt = 0; attempt <= PROGRESS.writeAttempts && !total; attempt++) {
        try {
            // Room ids are reused. A receipt per game also covers a lost write acknowledgement.
            var saved = nk.storageRead([receipt]);
            if (saved.length) {
                total = saved[0].value;
                repeat = true;
                break;
            }
            if (attempt === PROGRESS.writeAttempts)
                break;
            var obj = readObject(nk, seat.id, PROGRESS_KEY);
            var inSeason = Math.max(season, Number(obj && obj.value.season || 0));
            var before = progressFrom(obj ? obj.value : null, inSeason);
            var next = progressFrom(before, inSeason);
            if (cupFee !== undefined && next.cups) {
                var key = String(cupFee);
                next.cups[key] = (next.cups[key] || 0) + 1;
            }
            next.xp += xp;
            next.prestige += prestige;
            if (next.season === season)
                next.seasonPrestige += prestige;
            var kept = {
                xp: next.xp, prestige: next.prestige, season: next.season, seasonPrestige: next.seasonPrestige,
                shot: progressShot(before, next, parts),
            };
            nk.storageWrite(passWrites(nk, seat.id, endedAt, publicGame && xp > 0 ? 1 : 0).concat([
                { collection: COLLECTION, key: PROGRESS_KEY, userId: seat.id, value: next,
                    version: obj ? obj.version : '*', permissionRead: 1, permissionWrite: 0 },
                { collection: receipt.collection, key: gameId, userId: seat.id, value: kept,
                    version: '*', permissionRead: 0, permissionWrite: 0 },
            ]));
            total = kept;
        }
        catch (e) {
            error = String(e); // Version conflict: retry with the fresh object.
        }
    }
    if (!total) {
        logger.error('progress award_failed game=%s user=%s xp=%d prestige=%d error=%s', gameId, seat.id, xp, prestige, error);
        return { saved: false, boards: false, shot: null };
    }
    logger.info('progress award game=%s user=%s xp=%d prestige=%d total_xp=%d total_prestige=%d season=%d season_prestige=%d level=%d repeat=%s', gameId, seat.id, xp, prestige, total.xp, total.prestige, season, total.seasonPrestige, levelOf(total.xp, total.prestige).level, String(repeat));
    var boards = true;
    if (prestige > 0) {
        // Committed: a board that fails must not hide what was earned; the caller tries the game again.
        try {
            var prior = !repeat ? cupRank(nk, season, seat.id) : 0;
            writePrestigeRecords(nk, seat, total, season);
            if (!repeat && total.shot) {
                var current = cupRank(nk, season, seat.id);
                if (current > 0) {
                    total.shot.rankBefore = prior;
                    total.shot.rankAfter = current;
                }
            }
        }
        catch (e) {
            boards = false;
            logger.error('progress board_failed game=%s user=%s error=%s', gameId, seat.id, String(e));
        }
    }
    return { saved: true, boards: boards, shot: total.shot || null };
}
/** A game the table could not finish (totals or boards): kept for settlePendingProgress. False = storage refused it. */
function parkProgress(nk, logger, seat, gameId, parts, prestige, ended, won, tournament, cupFee) {
    try {
        nk.storageWrite([{ collection: PROGRESS_PENDING, key: gameId, userId: seat.id, permissionRead: 0, permissionWrite: 0,
                value: { seat: { id: seat.id, name: seat.name, avatar: seat.avatar, comparisons: seat.comparisons }, parts: parts, prestige: prestige, ended: ended, won: won, tournament: tournament, cupFee: cupFee } }]);
        return true;
    }
    catch (e) {
        logger.error('progress park_failed game=%s user=%s error=%s', gameId, seat.id, String(e));
        return false;
    }
}
function dropParkedProgress(nk, logger, userId, gameId) {
    try {
        nk.storageDelete([{ collection: PROGRESS_PENDING, key: gameId, userId: userId }]);
    }
    catch (e) {
        logger.warn('progress unpark_failed game=%s user=%s error=%s', gameId, userId, String(e));
    }
}
/** Finish the games kept by parkProgress with what each one kept (reasons, prestige, end): the season and
 *  the amounts are the game's, never recounted. Only the owner's own. Never throws. */
function settlePendingProgress(nk, logger, userId) {
    var objects = [];
    try {
        objects = nk.storageList(userId, PROGRESS_PENDING, 100, '').objects || [];
    }
    catch (e) {
        logger.error('progress pending_read_failed user=%s error=%s', userId, String(e));
    }
    for (var i = 0; i < objects.length; i++) {
        var value = objects[i].value || {};
        if (!value.ended || !value.parts)
            continue;
        var who = value.seat || {};
        try {
            var done = applyProgress(nk, logger, { id: userId, name: String(who.name || ''), avatar: Number(who.avatar || 0), comparisons: who.comparisons }, value.parts, Number(value.prestige || 0), objects[i].key, Number(value.ended), value.won, value.tournament, value.cupFee);
            if (!done.saved || !done.boards)
                continue;
            logger.info('progress pending_done game=%s user=%s', objects[i].key, userId);
            dropParkedProgress(nk, logger, userId, objects[i].key);
        }
        catch (e) {
            logger.error('progress pending_failed game=%s user=%s error=%s', objects[i].key, userId, String(e));
        }
    }
}
/** «Игры» with what each finished game gave to the level: a record written before its experience was saved
 *  takes the snapshot from the owner's receipt. An old receipt has none: nothing to show. */
function withProgress(nk, logger, userId, games) {
    var bare = games.filter(function (g) { return g.ended > 0 && !g.forfeit && !(g.extra && g.extra.progress); });
    if (bare.length === 0)
        return games;
    try {
        var shots = {};
        nk.storageRead(bare.map(function (g) { return { collection: PROGRESS_RECEIPTS, key: g.id, userId: userId }; }))
            .forEach(function (o) { if (o.value && o.value.shot)
            shots[o.key] = o.value.shot; });
        bare.forEach(function (g) {
            if (!shots[g.id])
                return;
            g.extra = g.extra || {};
            g.extra.progress = shots[g.id];
        });
    }
    catch (e) {
        logger.warn('progress receipts_read_failed user=%s error=%s', userId, String(e));
    }
    return games;
}
function writePrestigeRecords(nk, seat, total, season) {
    if (total.season === season) {
        createBoard(nk, seasonBoardId(season));
        nk.leaderboardRecordWrite(seasonBoardId(season), seat.id, seat.name, total.seasonPrestige, 0, { avatar: seat.avatar }, "best" /* nkruntime.OverrideOperator.BEST */);
    }
    nk.leaderboardRecordWrite(LEADERBOARD_PRESTIGE, seat.id, seat.name, total.prestige, 0, { avatar: seat.avatar }, "best" /* nkruntime.OverrideOperator.BEST */);
}
/** Every record of a deleted account, past seasons included. */
function deleteLeaderRecords(nk, logger, userId) {
    var boards = [LEADERBOARD_CHIPS, LEADERBOARD_PRESTIGE];
    for (var s = seasonAt(Date.now()).number; s >= 1; s--)
        boards.push(seasonBoardId(s), 'streak_s' + s, 'mastery_s' + s);
    for (var i = 0; i < boards.length; i++) {
        try {
            nk.leaderboardRecordDelete(boards[i], userId);
        }
        catch (e) {
            logger.debug('leaders delete_skipped board=%s user=%s error=%s', boards[i], userId, String(e));
        }
    }
}
/** Records → rows. Record usernames and avatars are snapshots; names come from the accounts, pictures from the
 *  profiles: both may have been changed since. */
function leaderRows(nk, records, userId) {
    var names = {};
    if (records.length > 0) {
        var users = nk.usersGetId(records.map(function (r) { return r.ownerId; })) || [];
        for (var u = 0; u < users.length; u++)
            names[users[u].userId] = users[u].displayName || users[u].username;
    }
    var avatars = {};
    if (records.length > 0) {
        try {
            nk.storageRead(records.map(function (r) { return { collection: COLLECTION, key: 'profile', userId: r.ownerId }; })).forEach(function (o) {
                if (o.value.avatar !== undefined)
                    avatars[o.userId] = Number(o.value.avatar);
            });
        }
        catch (e) {
            // The snapshot in the record is good enough.
        }
    }
    return records.map(function (r) {
        return { rank: Number(r.rank), user_id: r.ownerId, name: names[r.ownerId] || r.username || '', score: Number(r.score),
            avatar: avatars[r.ownerId] !== undefined ? avatars[r.ownerId] : Number((r.metadata || {}).avatar || 0), me: r.ownerId === userId };
    });
}
/** Payload {board: season | streak | mastery | hall | rich, scope: all | friends}; no board = rich (older clients).
 *  Answer: rows (the top, or every friend), near (the player and the neighbours, when below the
 *  top), me, goal {place, need}, season {number, ends_in_sec}. */
var rpcLeaders = function (ctx, logger, nk, payload) {
    var userId = ctx.userId;
    var req = parse(payload);
    var scope = req.scope === 'friends' ? 'friends' : 'all';
    var board = req.board === 'season' || req.board === 'hall' || req.board === 'streak' || req.board === 'mastery' ? req.board : 'rich';
    var now = Date.now();
    var season = seasonAt(now);
    var boardId = LEADERBOARD_CHIPS;
    if (board === 'hall')
        boardId = LEADERBOARD_PRESTIGE;
    var qualification;
    if (board === 'streak' || board === 'mastery') {
        settlePendingProgress(nk, logger, userId);
        boardId = board + '_s' + season.number;
        createBoard(nk, boardId);
        if (board === 'mastery') {
            var form = readObject(nk, userId, 'form_s' + season.number);
            qualification = { games: form ? Object.keys(form.value.games).length : 0, required: PROGRESS.masteryGames };
        }
    }
    if (board === 'season') {
        boardId = seasonBoardId(season.number);
        createBoard(nk, boardId);
    }
    var rows = [];
    var near = [];
    var mine = null;
    if (scope === 'all') {
        var list = nk.leaderboardRecordsList(boardId, [userId], PROGRESS.topRowsInside);
        var own = leaderRows(nk, list.ownerRecords || [], userId);
        mine = own.length > 0 ? own[0] : null;
        var inside = mine !== null && mine.rank <= PROGRESS.topRows;
        rows = leaderRows(nk, (list.records || []).slice(0, inside ? PROGRESS.topRowsInside : PROGRESS.topRows), userId);
        if (mine && !inside) {
            try {
                near = leaderRows(nk, nk.leaderboardRecordsHaystack(boardId, userId, PROGRESS.neighbours * 2 + 1, '', 0).records || [], userId);
            }
            catch (e) {
                logger.error('leaders neighbours_failed board=%s user=%s error=%s', boardId, userId, String(e));
                near = [mine];
            }
        }
    }
    else {
        var owners = [userId];
        var friends = nk.friendsList(userId, 100, 0).friends || [];
        for (var i = 0; i < friends.length; i++)
            if (friends[i].user)
                owners.push(friends[i].user.userId);
        rows = leaderRows(nk, nk.leaderboardRecordsList(boardId, owners, 1).ownerRecords || [], userId);
        rows.sort(function (a, b) { return b.score - a.score || a.rank - b.rank; });
        for (var k = 0; k < rows.length; k++) {
            rows[k].rank = k + 1;
            if (rows[k].me)
                mine = rows[k];
        }
    }
    logger.debug('rpc leaders user=%s board=%s scope=%s rows=%d near=%d', userId, board, scope, rows.length, near.length);
    var prize;
    if (board === 'season') {
        try {
            prize = seasonForecast(nk, userId, season);
        }
        catch (e) {
            logger.warn('season forecast_failed error=%s', String(e));
        }
    }
    return ok({
        prize: prize, board: board, scope: scope, qualification: qualification, rows: rows, near: near, me: mine, goal: nextGoal(near.length > 0 ? near : rows, mine),
        season: { number: season.number, ends_in_sec: Math.max(0, Math.ceil((season.endsAt - now) / 1000)) },
    });
};
// Prizes of levels by their kinds. The catalogue LEVEL_REWARDS (config.ts) says what a level gives: any number of
// prizes of any kinds. A kind behaves in one of two ways:
//   · permanent item (title, phrase, emoji, throw, any kind not named here): owned forever, kept by its key
//     `kind:id` in LEVEL_ITEMS_KEY (leaders.ts, grantRewards). What may be put on has a slot of its own with its
//     own check (a title: bc_set_title); a reaction has none and works as soon as it is owned.
//   · counted prize (an `amount` in the catalogue): paid once by the server through COUNTED_REWARDS, never kept
//     among the items. The payment and its mark `kind:id` in LEVEL_GRANTS_KEY are one write.
/** Counted kinds → what `amount` of them changes in the wallet. A new one (tickets, packs) needs an entry here. */
var COUNTED_REWARDS = {
    chips: function (amount) { return amount; },
};
/** Reactions everybody has: ids 0..n-1 of the protocol (concept/reactions.md). */
var FREE_REACTIONS = { emoji: 8, phrase: 8, 'throw': 5 };
/** Reactions that are prizes: `kind:number` of the protocol → the reward that opens it. Numbers are never reused
 *  nor moved: clients of every version draw by them. */
var REWARD_REACTIONS = {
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
function hasOwn(map, key) {
    return Object.prototype.hasOwnProperty.call(map, key);
}
/** The reward that opens this reaction: '' = free for everybody, null = no such reaction. */
function reactionReward(kind, id) {
    if (!hasOwn(FREE_REACTIONS, kind) || typeof id !== 'number' || id % 1 !== 0 || id < 0)
        return null;
    if (id < FREE_REACTIONS[kind])
        return '';
    var key = kind + ':' + id;
    return hasOwn(REWARD_REACTIONS, key) ? REWARD_REACTIONS[key] : null;
}
function isCounted(item) {
    return item.amount !== undefined || hasOwn(COUNTED_REWARDS, item.kind);
}
function grantsBox(value) {
    var v = value || {};
    return { paid: (v.paid || []).slice(), unseen: (v.unseen || []).slice() };
}
/** Pays the counted prizes of the levels passed that were not paid yet: chips and marks together or not at all,
 *  so a repeat, a second device or a lost answer never pays twice. null = not readable now. */
function grantCounted(nk, logger, userId, level) {
    for (var attempt = 0; attempt < PROGRESS.writeAttempts; attempt++) {
        try {
            var obj = readObject(nk, userId, LEVEL_GRANTS_KEY);
            var box = grantsBox(obj && obj.value);
            var known = {};
            box.paid.forEach(function (item) { known[rewardKey(item)] = true; });
            var chips = 0;
            var added = 0;
            LEVEL_REWARDS.forEach(function (item) {
                var key = rewardKey(item);
                var amount = Number(item.amount);
                if (!isCounted(item) || known[key] || !item.id || item.level < 1 || item.level > level || item.level % 1 !== 0)
                    return;
                if (!hasOwn(COUNTED_REWARDS, item.kind) || !(amount > 0) || amount % 1 !== 0) {
                    logger.error('progress grant_unknown kind=%s id=%s', item.kind, item.id); // Waits for a server that can pay it.
                    return;
                }
                known[key] = true;
                chips += COUNTED_REWARDS[item.kind](amount);
                added++;
                box.paid.push({ level: item.level, kind: item.kind, id: item.id, amount: amount });
                box.unseen.push(key);
            });
            if (added > 0) {
                commitContracts(nk, logger, userId, [{ collection: COLLECTION, key: LEVEL_GRANTS_KEY, userId: userId, value: box,
                        version: obj ? obj.version : '*', permissionRead: 1, permissionWrite: 0 }], chips, { reason: 'level_reward' });
                logger.info('progress grants_paid user=%s count=%d chips=%d', userId, added, chips);
            }
            return box;
        }
        catch (e) {
            if (attempt + 1 === PROGRESS.writeAttempts)
                logger.error('progress grants_failed user=%s error=%s', userId, String(e));
        }
    }
    return null;
}
/** Counted prizes that were on the player's screen (as markRewardsSeen). null = not saved. */
function markGrantsSeen(nk, logger, userId, keys) {
    for (var attempt = 0; attempt < PROGRESS.writeAttempts; attempt++) {
        try {
            var obj = readObject(nk, userId, LEVEL_GRANTS_KEY);
            if (!obj)
                return [];
            var box = grantsBox(obj.value);
            var left = box.unseen.filter(function (key) { return keys.indexOf(key) < 0; });
            if (left.length === box.unseen.length)
                return left;
            box.unseen = left;
            writeObject(nk, userId, LEVEL_GRANTS_KEY, box, obj.version);
            return left;
        }
        catch (e) {
            if (attempt + 1 === PROGRESS.writeAttempts)
                logger.error('progress grants_seen_failed user=%s error=%s', userId, String(e));
        }
    }
    return null;
}
/** Keys of the reactions among these items: what the table lets their owner send. */
function ownedReactions(items) {
    return items.filter(function (item) { return hasOwn(FREE_REACTIONS, item.kind); }).map(rewardKey);
}
// Free calendar pass. The write is part of the same transaction as the game or contract receipt.
var PASS_KEY = 'club_pass';
var PASS_STEPS = [
    { need: 2, key: 'phrase:bravo' }, { need: 5, key: 'back:deco' },
    { need: 9, key: 'cloth:blue' }, { need: 14, key: 'throw:star' },
    { need: 20, key: 'effect:gold' }, { need: 27, key: 'back:casino' },
    { need: 35, key: 'cloth:wine' }, { need: 45, key: 'avatar:magician' },
];
function passState(value) {
    var v = value || {};
    return JSON.parse(JSON.stringify({ scores: v.scores || {}, owned: v.owned || [], equipped: v.equipped || {} }));
}
function passFor(nk, user) {
    var obj = readObject(nk, user, PASS_KEY);
    return passState(obj && obj.value);
}
function passReactions(nk, user) {
    return passFor(nk, user).owned.filter(function (key) {
        return key === 'throw:star' || key === 'phrase:bravo';
    });
}
function passWrites(nk, user, ended, points) {
    if (points <= 0)
        return [];
    var obj = readObject(nk, user, PASS_KEY);
    var pass = passState(obj && obj.value);
    var season = String(seasonAt(ended).number);
    var prior = pass.scores[season] || 0;
    var score = Math.min(60, prior + points);
    if (score === prior)
        return [];
    pass.scores[season] = score;
    PASS_STEPS.concat([{ need: 60, key: 'badge:' + season }]).forEach(function (step) {
        if (step.need <= score && pass.owned.indexOf(step.key) < 0)
            pass.owned.push(step.key);
    });
    return [contractWrite(user, COLLECTION, PASS_KEY, pass, obj ? obj.version : '*')];
}
function passView(pass, now) {
    var season = seasonAt(now);
    return { season: season.number, ends: season.endsAt, score: pass.scores[String(season.number)] || 0,
        steps: PASS_STEPS.concat([{ need: 60, key: 'badge:' + season.number }]), owned: pass.owned, equipped: pass.equipped };
}
var rpcEquip = function (ctx, logger, nk, payload) {
    var req = parse(payload);
    var user = ctx.userId;
    if (['back', 'cloth', 'effect', 'showcase'].indexOf(req.slot) < 0 || typeof req.key !== 'string')
        return fail('bad_slot');
    for (var attempt = 0; attempt < PROGRESS.writeAttempts; attempt++) {
        try {
            var obj = readObject(nk, user, PASS_KEY);
            var pass = passState(obj && obj.value);
            if (req.slot === 'showcase') {
                var keys = req.key.split(',');
                var cups = readProgress(nk, user).cups || {};
                if (keys.length > 3 || !keys.every(function (key, index) {
                    if (keys.indexOf(key) !== index)
                        return false;
                    if (/^cup:(0|100|500|2500|10000|50000)$/.test(key))
                        return cups[key.slice(4)] > 0;
                    return /^badge:[0-9]+$/.test(key) && pass.owned.indexOf(key) >= 0;
                }))
                    return fail('locked');
            }
            else if (req.key && (req.key.split(':')[0] !== req.slot || pass.owned.indexOf(req.key) < 0))
                return fail('locked');
            pass.equipped[req.slot] = req.key;
            nk.storageWrite([contractWrite(user, COLLECTION, PASS_KEY, pass, obj ? obj.version : '*')]);
            return ok({ pass: passView(pass, Date.now()) });
        }
        catch (_) { /* another device may have earned a prize */ }
    }
    return fail('busy');
};
var SKILL_KEY = 'match_skill';
function initialSkill() {
    return { rating: SKILL.initial, rd: SKILL.deviation, sigma: SKILL.volatility };
}
function readSkills(nk, ids) {
    var result = {};
    var rows = nk.storageRead(ids.map(function (userId) { return { collection: COLLECTION, key: SKILL_KEY, userId: userId }; }));
    rows.forEach(function (row) { result[row.userId] = row.value; });
    return result;
}
function nextSkill(self, games) {
    if (!games.length)
        return self;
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
    function f(x) {
        var e = Math.exp(x), sum = phi * phi + variance + e;
        return e * (delta * delta - sum) / (2 * sum * sum) - (x - a) / (SKILL.tau * SKILL.tau);
    }
    var lo = a - SKILL.tau, hi = a + SKILL.tau;
    while (hi < 60 && f(hi) > 0)
        hi += SKILL.tau;
    for (var i = 0; i < 40; i++) {
        var mid = (lo + hi) / 2;
        if (f(mid) > 0)
            lo = mid;
        else
            hi = mid;
    }
    var sigma = Math.exp((lo + hi) / 4);
    var weight = 1 / (1 / (phi * phi + sigma * sigma) + precision);
    return { rating: self.rating + scale * weight * residual, rd: scale * Math.sqrt(weight), sigma: sigma };
}
function skillWrite(nk, user, games) {
    var obj = readObject(nk, user, SKILL_KEY);
    return contractWrite(user, COLLECTION, SKILL_KEY, nextSkill(obj ? obj.value : initialSkill(), games), obj ? obj.version : '*');
}
function compareSeats(state, placements) {
    if (!state.skills)
        return;
    var ranks = [];
    placements.forEach(function (group, rank) { group.forEach(function (seat) { ranks[seat] = rank; }); });
    state.seats.forEach(function (seat, i) {
        if (!seat.human)
            return;
        var comparisons = [];
        state.seats.forEach(function (other, j) {
            if (i === j || !other.human)
                return;
            var opponent = state.skills[other.id] || initialSkill();
            var mine = seat.forfeit ? state.size : ranks[i];
            var theirs = other.forfeit ? state.size : ranks[j];
            comparisons.push({ rating: opponent.rating, rd: opponent.rd, score: mine === theirs ? 0.5 : mine < theirs ? 1 : 0 });
        });
        seat.comparisons = comparisons;
    });
}
function searchBand(state) {
    if (!state.searchDeadline)
        return 0;
    var elapsed = 1 - (state.searchDeadline - state.tick) / secTicks(state.cfg.searchSec);
    var band = 0;
    for (var i = 1; i < SKILL.bands.length; i++)
        if (elapsed + 1e-9 >= SKILL.bands[i].from)
            band = i;
    return band;
}
// Soft preference only. Never open another table to avoid a skill difference.
function chooseTable(nk, logger, user, tables) {
    if (!tables.length)
        return '';
    if (tables.length === 1)
        return tables[0].id;
    var ids = [user];
    tables.forEach(function (t) { ids = ids.concat(t.users); });
    var skills = {};
    try {
        skills = readSkills(nk, ids);
    }
    catch (e) {
        logger.warn('skill lookup failed: %s', e);
    }
    var mine = (skills[user] || initialSkill()).rating;
    function gap(t) {
        var total = 0;
        t.users.forEach(function (id) { total += Math.abs((skills[id] || initialSkill()).rating - mine); });
        return total / Math.max(1, t.users.length);
    }
    tables.sort(function (a, b) {
        if (!a.users.length || !b.users.length)
            return b.users.length - a.users.length;
        var x = gap(a), y = gap(b);
        var ax = Math.max(0, x - SKILL.bands[a.band].gap);
        var by = Math.max(0, y - SKILL.bands[b.band].gap);
        return ax - by || b.band - a.band || b.users.length - a.users.length || x - y || (a.id < b.id ? -1 : a.id === b.id ? 0 : 1);
    });
    return tables[0].id;
}
// Server-only, best effort. Storage belongs to the account; no names, cards or opponent IDs.
var METRIC_DAY = 'analytics_day';
var METRIC_GAME = 'analytics_game';
var METRIC_CANCEL = 'analytics_cancel';
function metricRow(userId, collection, key, value) {
    return { userId: userId, collection: collection, key: key, value: value, permissionRead: 0, permissionWrite: 0 };
}
function recordVisit(nk, logger, userId) {
    try {
        var day = contractDayOf(Date.now());
        var row = metricRow(userId, METRIC_DAY, day, { active: true });
        if (!nk.storageRead([{ collection: METRIC_DAY, key: day, userId: userId }]).length)
            nk.storageWrite([row]);
    }
    catch (_) {
        logger.warn('analytics visit unavailable');
    }
}
function recordCancellation(nk, logger, s, state, voluntary) {
    try {
        nk.storageWrite([metricRow(s.id, METRIC_CANCEL, nk.uuidv4(), {
                mode: state.mode, size: state.size, fee: state.fee, reason: voluntary ? 'cancel' : 'disconnect',
                wait: Math.max(0, Date.now() - s.queuedAt), budget: state.cfg.searchSec
            })]);
    }
    catch (_) {
        logger.warn('analytics cancellation unavailable');
    }
}
function recordTable(nk, logger, state, finished) {
    try {
        var rows = [];
        var humans = state.seats.filter(function (s) { return s.human; }).length;
        state.seats.forEach(function (s, i) {
            if (!s.human)
                return;
            var shot = state.progress[i];
            rows.push(metricRow(s.id, METRIC_GAME, state.gameId, {
                kind: state.kind, mode: state.mode, size: state.size, fee: state.fee, rematch: state.reserved,
                humans: humans, started: state.startedAt, budget: state.cfg.searchSec,
                wait: s.queuedAt ? Math.max(0, state.startedAt - s.queuedAt) : null,
                duration: finished ? Math.max(0, state.endedAt - state.startedAt) : null,
                exit: finished ? s.exitKind || 'none' : null,
                completed: finished && (s.exitKind === 'free' || (!s.forfeit && !s.away && !!s.presence)),
                lost: !!s.lostLink, away: !!s.away,
                xp: shot ? shot.xp : null, level: shot ? shot.after.level : null
            }));
        });
        if (rows.length) {
            try {
                nk.storageWrite(rows);
            }
            catch (_) {
                // A deleted account must not block the other participants.
                rows.forEach(function (r) {
                    try {
                        nk.storageWrite([r]);
                    }
                    catch (_) {
                        logger.warn('analytics participant unavailable');
                    }
                });
            }
        }
    }
    catch (_) {
        logger.warn('analytics game unavailable');
    }
}
// Authoritative table (concept/tech.md «Протокол партии»). One Nakama match = one table:
// public («Быстрая игра» / «На вылет» / клуб профессионалов) or a friends room. The first mission
// is played on the client (src/game/scenes/lesson), no match runs for it.
// Clients send intents only; every client gets its own view (own hand, public data of the rest).
/** Client → server. */
var OP_PLAY = 1;
var OP_CHECK = 2;
var OP_REACT = 3;
var OP_BACK = 4;
var OP_LEAVE = 5;
var OP_CONFIG = 6;
var OP_ADD_BOT = 7;
var OP_START = 8;
var OP_RESPECT = 9;
var OP_AGAIN = 10;
var OP_NEXT = 11;
var OP_REMOVE_BOT = 12;
var OP_REMATCH = 13;
/** Server → client. */
var OP_VIEW = 100;
var OP_REACTION = 101;
var OP_ERROR = 102;
var OP_REMATCH_STATE = 103;
/** Nakama hands the match state back as Go-wrapped data on every call (its arrays are not JS
 *  arrays: concat / sort misbehave). Copy it into plain JS and put the class methods back. */
function rehydrate(raw) {
    var state = JSON.parse(JSON.stringify(raw));
    Object.setPrototypeOf(state.rng, SeedRng.prototype);
    if (state.deal)
        Object.setPrototypeOf(state.deal, Deal.prototype);
    if (state.series)
        Object.setPrototypeOf(state.series, Series.prototype);
    if (!state.payouts)
        state.payouts = [];
    return state;
}
function secTicks(sec) {
    return Math.max(1, Math.round(sec * CONFIG.tickRate));
}
function botDelay(state, min, max) {
    var sec = (min + state.rng.next() * (max - min)) * state.cfg.botDelayScale;
    return Math.max(1, Math.round(sec * CONFIG.tickRate));
}
function humansSeated(state) {
    return state.seats.filter(function (s) { return s.human && !s.left; });
}
function connectedHumans(state) {
    return state.seats.filter(function (s) { return s.human && !s.left && s.presence !== null; });
}
function seatOfUser(state, userId) {
    for (var i = 0; i < state.seats.length; i++)
        if (state.seats[i].human && state.seats[i].id === userId)
            return i;
    return -1;
}
/** Someone sees the table (a player or a watcher), so it keeps a human pace. */
function anyoneAtTable(state) {
    return connectedHumans(state).length + state.watchers.length > 0;
}
/** A player who left may watch the game only if nothing was left for them there: cards gone or
 *  eliminated fairly. Who quit early or surrendered never comes back to that table. */
function mayWatch(seat) {
    return seat.left && !seat.forfeit;
}
/** This user is looking at the table now, from their seat or as a watcher. */
function isAtTable(state, seat) {
    return seat.presence !== null || state.watchers.some(function (w) { return w.id === seat.id; });
}
/** What leaving costs this seat now. The rule lives here; the client only finds words for it.
 *  free: nothing to lose (cards gone, eliminated, watching) · forfeit: a bot plays the hand out, the
 *  prize burns · surrender: out of the tournament at once, no prize. */
function leaveCost(state, seat) {
    if (seat < 0 || state.seats[seat].left)
        return 'free';
    if (state.phase !== 'playing' && state.phase !== 'interlude')
        return 'free';
    if (state.mode === 'series')
        return state.series.alive.indexOf(seat) >= 0 ? 'surrender' : 'free';
    var deal = state.deal;
    return deal.phase !== 'done' && deal.players[deal.indexOfSeat(seat)].exit === 0 ? 'forfeit' : 'free';
}
function updateLabel(state, dispatcher) {
    var label = JSON.stringify({
        p: state.kind === 'friends' ? state.phase : undefined,
        n: state.kind === 'friends' ? state.seats.length : undefined,
        a: state.kind === 'friends' ? humansSeated(state).map(function (s) { return s.presence ? s.avatar : -1; }) : undefined,
        k: state.kind, m: state.mode, s: state.size, f: state.fee,
        o: state.kind === 'public' && !state.reserved && state.phase === 'waiting' && state.seats.length < state.size ? 1 : 0,
        band: state.kind === 'public' && !state.reserved && state.phase === 'waiting' ? searchBand(state) : undefined,
        u: humansSeated(state).map(function (s) { return s.id; }),
    });
    if (label !== state.label) {
        state.label = label;
        dispatcher.matchLabelUpdate(label);
    }
}
function newBot(state, nk) {
    var used = state.seats.map(function (s) { return s.name; });
    var free = BOT_NAMES.filter(function (n) { return used.indexOf(n) < 0; });
    var name = (free.length ? free[randInt(state.rng, free.length)] : 'Гость');
    var usedAvatars = state.seats.map(function (s) { return s.avatar; });
    var avatar = randInt(state.rng, AVATAR_COUNT);
    for (var k = 0; k < AVATAR_COUNT && usedAvatars.indexOf(avatar) >= 0; k++) {
        avatar = (avatar + 1) % AVATAR_COUNT;
    }
    var id = nk.uuidv4();
    // Out of the id, not of the table's random numbers: the deals stay as they were.
    var level = 1 + hashString(id) % BOT_LEVELS;
    return {
        id: id, name: name, avatar: avatar, bot: true, human: false, left: false, forfeit: false,
        style: randInt(state.rng, BOT_STYLES.length), presence: null, away: false, skips: 0,
        respect: 3 + randInt(state.rng, 40), paid: 0, ready: true, reacts: [], respected: [], caught: 0,
        level: level, title: eldestTitle(LEVEL_REWARDS.filter(function (item) { return item.level <= level; })),
    };
}
/** Level and title of a person for the others at the table, and the reactions they may send. A storage failure
 *  keeps what was known. */
function refreshLook(nk, logger, seat) {
    try {
        var progress = readProgress(nk, seat.id);
        var level = levelOf(progress.xp, progress.prestige).level;
        var profile = readProfile(nk, seat.id);
        var box = grantRewards(nk, logger, seat.id, level);
        if (box)
            seat.reactions = ownedReactions(box.items);
        seat.reactions = (seat.reactions || []).concat(passReactions(nk, seat.id));
        seat.title = shownTitle(profile, box);
        if (seat.title === KING_TITLE && !ownsSeasonTitle(nk, seat.id))
            seat.title = box ? box.defaultTitle : '';
        seat.level = level;
        seat.cups = progress.cups;
    }
    catch (e) {
        logger.warn('match look_failed user=%s error=%s', seat.id, String(e));
    }
}
/** `presence` null: the seat is kept for somebody on the way (a rematch). */
function humanSeat(nk, logger, userId, presence) {
    var profile = readProfile(nk, userId);
    var seat = {
        id: userId, name: displayNameOf(nk, userId), avatar: profile.avatar, bot: false,
        human: true, left: false, forfeit: false, style: 0, presence: presence, away: false, skips: 0,
        respect: profile.respect, paid: 0, ready: false, reacts: [], respected: [], caught: 0, completed: profile.completedGames,
    };
    refreshLook(nk, logger, seat);
    return seat;
}
/** `completed_games` of the view: the viewer's own count (frozen at join) at a public quick table,
 *  the cap everywhere else (series, friends: no newcomer treatment). A watcher gets the
 *  count of their former seat. */
function completedGamesFor(state, own) {
    var cap = CONFIG.completedGamesCap;
    if (state.kind !== 'public' || state.mode !== 'quick' || own < 0 || !state.seats[own])
        return cap;
    var n = state.seats[own].completed;
    return n === undefined ? cap : Math.max(0, Math.min(cap, n));
}
// ---------------------------------------------------------------- views
function dealIndex(state, seat) {
    return state.deal ? state.deal.indexOfSeat(seat) : -1;
}
function seatOfIndex(state, index) {
    return state.deal && index >= 0 ? state.deal.players[index].seat : -1;
}
function publicEvent(e, mySeat) {
    var copy = {};
    for (var k in e)
        copy[k] = e[k];
    if (e.seat !== mySeat || mySeat < 0)
        delete copy.cards;
    return copy;
}
/** `me` = the seat that plays (-1 for a watcher), `own` = the seat whose result this is (a watcher's
 *  former seat, -1 for a friend who only waits). */
function viewFor(state, me, own) {
    var deal = state.deal;
    var alive = state.series ? state.series.alive : [];
    var seats = state.seats.map(function (s, i) {
        var idx = dealIndex(state, i);
        var p = idx >= 0 && deal ? deal.players[idx] : null;
        // Bots are named only in friends rooms (the host adds them); public bots look like players.
        var shownBot = state.kind !== 'public' && s.bot && !s.human;
        return {
            seat: i, id: s.id, name: s.name, avatar: s.avatar,
            bot: shownBot, cups: s.cups || {}, level: shownBot ? undefined : s.level, title: shownBot ? undefined : s.title,
            host: state.kind === 'friends' && s.id === state.host,
            connected: !s.human || s.presence !== null,
            away: s.away, left: s.left, respect: s.respect, ready: s.ready,
            alive: state.series ? alive.indexOf(i) >= 0 : true,
            cards: p ? p.hand.length : 0,
            minus: p ? p.minus.slice() : [],
            out: p ? p.exit > 0 : false,
        };
    });
    var d = null;
    if (deal) {
        var dead = [];
        for (var j = 0; j < deal.players.length; j++) {
            for (var m = 0; m < deal.players[j].minus.length; m++)
                dead.push({ rank: deal.players[j].minus[m], seat: deal.players[j].seat });
        }
        var r = deal.reveal;
        var acting = deal.phase === 'open' || deal.phase === 'reply';
        // Automatic moves use their scheduled delay, without the human network grace period.
        var automatic = acting && state.actDue > 0;
        var timed = acting && state.turnDeadline > 0;
        d = {
            phase: deal.phase, deck: deal.deck.length, pile: deal.pile.length, packets: deal.packets.slice(),
            packet: deal.packet.length, claim: deal.rank, actor: seatOfIndex(state, deal.actor),
            last: seatOfIndex(state, deal.last), opener: seatOfIndex(state, deal.opener),
            mandatory: deal.mandatory(), dead: dead, min_rank: deal.minRank, hand_size: deal.handSize, round: deal.rounds,
            reveal: r ? { pick: r.pick, card: r.card, truth: r.truth, loser: seatOfIndex(state, r.loser), checker: seatOfIndex(state, r.checker), rank: r.rank, count: r.count } : null,
            turn_total: automatic ? (state.actDue - state.turnStarted) / CONFIG.tickRate : timed ? state.timer : 0,
            turn_left: automatic ? Math.max(0, state.actDue - state.tick) / CONFIG.tickRate
                : timed ? Math.max(0, (state.turnDeadline - state.tick) / CONFIG.tickRate - state.cfg.turnGraceSec) : 0,
        };
    }
    var hand = [];
    var mi = dealIndex(state, me);
    if (deal && mi >= 0)
        hand = deal.players[mi].hand.slice().sort(function (a, b) { return a - b; });
    var res = null;
    if (state.result) {
        res = {
            standings: state.result.standings, out: state.result.out, placements: state.result.placements,
            prizes: state.result.prizes, final: state.result.final,
            coins: own >= 0 ? state.result.prizes[own] || 0 : 0,
            place: own >= 0 ? placeOf(state.result.placements, own) : 0,
        };
        // Not paid yet: the owner is not told of chips (others see the prize of the place, not a payment).
        if (own >= 0 && state.result.final && prizeWaiting(state, state.seats[own].id)) {
            var shownPrizes = {};
            for (var ps in state.result.prizes)
                shownPrizes[ps] = state.result.prizes[ps];
            shownPrizes[own] = 0;
            res.prizes = shownPrizes;
            res.coins = 0;
            res.prize_pending = true;
        }
        if (state.result.final) {
            var extra = resultExtra(state, own);
            if (extra.moment)
                res.moment = extra.moment;
            if (extra.personalStats)
                res.personalStats = extra.personalStats;
            if (extra.progress)
                res.progress = extra.progress;
            if (extra.contracts)
                res.contracts = extra.contracts;
            else if (own >= 0 && state.contracts.some(function (c) { return c.game === state.gameId && c.seat === own; }))
                res.contracts_pending = true;
            if (state.result.awards) {
                res.awards = {};
                for (var key in state.result.awards) {
                    if (res.prize_pending && Number(key) === own)
                        continue;
                    res.awards[key] = state.result.awards[key];
                }
            }
            for (var f = 0; f < seats.length; f++)
                seats[f].forfeit = state.seats[f].forfeit;
        }
    }
    // Own bonuses so far, chips not paid yet: nobody else's view may even hint at them before the end.
    var mine = state.phase === 'playing' && own >= 0 && !state.seats[own].forfeit ? state.awards.seats[own] : null;
    return {
        bonus: mine ? awardTotal(mine.items) : 0,
        game: state.gameId, kind: state.kind, mode: state.mode, fee: state.fee, size: state.size, timer: state.timer,
        phase: state.phase, code: state.code, company: state.company, me: me, own: own,
        leave: leaveCost(state, me),
        decided_place: state.phase === 'playing' && me >= 0 && state.series && deal
            ? state.series.decidedPlace(deal, me) : undefined,
        completed_games: completedGamesFor(state, own),
        search_left: state.phase === 'waiting' && state.kind === 'public' && state.searchDeadline > 0
            ? Math.max(0, (state.searchDeadline - state.tick) / CONFIG.tickRate) : 0,
        search_total: state.cfg.searchSec,
        deal_no: state.series ? state.series.dealNo : 0,
        seats: seats, deal: d, hand: hand, history: state.history.slice(-CONFIG.historySize), result: res,
        watchers: state.watchers.map(function (w) { return w.name; }),
        rematch: state.phase === 'finished' && state.rematch ? rematchFor(state, me) : undefined,
        reserved: (state.reserved && state.phase === 'waiting') || undefined,
        next_left: state.phase === 'interlude' ? Math.max(0, (state.phaseDue - state.tick) / CONFIG.tickRate) : 0,
    };
}
function sendViews(state, dispatcher, events) {
    if (state.kind === 'friends')
        updateLabel(state, dispatcher);
    for (var i = 0; i < state.seats.length; i++) {
        var s = state.seats[i];
        if (!s.human || s.presence === null)
            continue;
        var mine = events.filter(function (e) { return e.t !== 'award' || e.seat === i; }).map(function (e) { return publicEvent(e, i); });
        dispatcher.broadcastMessage(OP_VIEW, JSON.stringify({ view: viewFor(state, i, i), events: mine }), [s.presence]);
    }
    if (state.watchers.length === 0)
        return;
    var pub = events.filter(function (e) { return e.t !== 'award'; }).map(function (e) { return publicEvent(e, -1); });
    for (var k = 0; k < state.watchers.length; k++) {
        var w = state.watchers[k];
        dispatcher.broadcastMessage(OP_VIEW, JSON.stringify({ view: viewFor(state, -1, seatOfUser(state, w.id)), events: pub }), [w.presence]);
    }
}
function sendError(dispatcher, presence, code) {
    dispatcher.broadcastMessage(OP_ERROR, JSON.stringify({ error: code }), [presence]);
}
/** Public history for the move log («История ходов»): no hidden cards. */
function recordHistory(state, events) {
    for (var i = 0; i < events.length; i++) {
        var e = events[i];
        if (e.t === 'turn' || e.t === 'draw' || e.t === 'collect' || e.t === 'done')
            continue;
        var entry = { t: e.t, seat: e.seat };
        if (e.count !== undefined)
            entry.count = e.count;
        if (e.rank !== undefined)
            entry.rank = e.rank;
        if (e.t === 'reveal') {
            entry.card = e.card;
            entry.truth = e.truth;
            entry.loser = e.loser;
        }
        if (e.t === 'play')
            entry.open = e.open;
        state.history.push(entry);
    }
    if (state.history.length > CONFIG.historySize * 2)
        state.history = state.history.slice(-CONFIG.historySize);
}
// ---------------------------------------------------------------- flow
function startTable(state, nk, logger, dispatcher, ctx) {
    if (state.kind === 'public' && !state.reserved) {
        var ids = humansSeated(state).map(function (s) { return s.id; });
        var skills = {};
        try {
            skills = readSkills(nk, ids);
            if (ids.length > 1)
                state.skills = skills;
        }
        catch (e) {
            logger.warn('unrated table: %s', e);
        }
        state.botLevel = botLevelFor(ids.map(function (id) { return (skills[id] || initialSkill()).rating; }), state.mode === 'series' ? state.fee : 0);
    }
    while (state.seats.length < state.size)
        state.seats.push(newBot(state, nk));
    var order = [];
    for (var i = 0; i < state.seats.length; i++)
        order.push(i);
    state.series = new Series(state.mode, order, state.kind === 'public');
    state.result = null;
    state.moment = null;
    state.personal = newPersonal();
    state.shots = {};
    state.progress = {};
    state.endedAt = 0;
    state.rematch = null;
    state.awards = newAwards(state.kind === 'public' && state.mode === 'quick' && state.fee === 0 ? state.cfg.awardCap : 0);
    state.history = [];
    state.gameId = nk.uuidv4();
    state.startedAt = Date.now();
    for (var h = 0; h < state.seats.length; h++) {
        var s = state.seats[h];
        s.caught = 0;
        if (!s.human || s.left)
            continue;
        refreshLook(nk, logger, s);
        if (state.awards.cap > 0 && s.level) {
            if (!state.awards.bonuses)
                state.awards.bonuses = [];
            state.awards.bonuses[h] = clubPercent(s.level);
        }
        setActiveMatch(nk, s.id, ctx.matchId);
        saveGame(nk, logger, s.id, gameRecord(state, ctx.matchId, h, null, {}));
    }
    recordTable(nk, logger, state, false);
    logger.info('match start match=%s kind=%s mode=%s fee=%d seats=%d humans=%d', ctx.matchId, state.kind, state.mode, state.fee, state.seats.length, humansSeated(state).length);
    return beginDeal(state, logger, ctx);
}
function beginDeal(state, logger, ctx) {
    state.seed = cryptoSeedFromRng(state);
    var dealRng = makeRng(state.seed);
    var series = state.series;
    state.deal = series.nextDeal(dealRng);
    state.phase = 'playing';
    state.result = null;
    for (var i = 0; i < state.seats.length; i++)
        state.seats[i].ready = state.seats[i].bot;
    state.history.push({ t: 'deal', seat: -1, count: series.dealNo });
    logger.info('match deal match=%s deal=%d seed=%d first=%d players=%d', ctx.matchId, series.dealNo, state.seed, series.firstSeat, state.deal.players.length);
    var events = state.deal.takeEvents();
    events.unshift({ t: 'deal', seat: -1, count: series.dealNo });
    scheduleTurn(state);
    return events;
}
/** The match RNG is seeded from a crypto source at init; every deal draws a fresh seed from it. */
function cryptoSeedFromRng(state) {
    return Math.floor(state.rng.next() * 4294967296) >>> 0;
}
/** Arm the timer / bot move for whoever acts now. */
function scheduleTurn(state) {
    state.actDue = 0;
    state.turnDeadline = 0;
    state.revealDue = 0;
    var deal = state.deal;
    if (!deal || state.phase !== 'playing')
        return;
    if (deal.phase === 'reveal') {
        state.revealDue = state.tick + secTicks(state.cfg.revealSec);
        return;
    }
    if (deal.phase !== 'open' && deal.phase !== 'reply')
        return;
    var seat = state.seats[deal.players[deal.actor].seat];
    var nobody = !anyoneAtTable(state);
    if (seat.bot || nobody) {
        state.actDue = state.tick + (nobody ? 1 : botDelay(state, state.cfg.botMinSec, state.cfg.botMaxSec));
    }
    else if (seat.away) {
        state.actDue = state.tick + botDelay(state, state.cfg.autoMinSec, state.cfg.autoMaxSec);
    }
    else {
        var limit = state.timer > 0 ? state.timer : seat.presence === null ? state.cfg.offlineTurnSec : 0;
        if (limit > 0)
            state.turnDeadline = state.tick + secTicks(limit + state.cfg.turnGraceSec);
    }
    state.turnStarted = state.tick;
}
/** A bot of the table itself, not one playing for a person who left. */
function isTableBot(s) {
    return s.bot && !s.human;
}
function afterAction(state, nk, logger, dispatcher, ctx, manual) {
    if (manual === void 0) { manual = false; }
    var deal = state.deal;
    if (deal.phase !== 'done' && deal.rounds > CONFIG.maxDealRounds) {
        logger.error('match deal_round_cap match=%s rounds=%d', ctx.matchId, deal.rounds);
        deal.phase = 'done';
    }
    var events = deal.takeEvents();
    notePersonalStats(state, events, manual);
    recordHistory(state, events);
    if (events.some(function (e) { return e.t === 'reveal'; }))
        noteMoment(state);
    countCaught(state, events, manual);
    queueBotReactions(state, events);
    // After the public log: an award is news for its owner only (sendViews).
    // A table's bot earns signs by its own moves too: a result without them would tell bots from people.
    var own = manual || events.some(function (e) { return (e.t === 'play' || e.t === 'reveal') && isTableBot(state.seats[e.seat]); });
    events = events.concat(noteAwards(state.awards, deal, events, own, CONFIG.awards).map(function (a) {
        return { t: 'award', seat: a.seat, no: a.no, awards: a.items };
    }));
    if (deal.phase === 'done') {
        events = events.concat(endDeal(state, nk, logger, dispatcher, ctx));
    }
    else {
        scheduleTurn(state);
    }
    sendViews(state, dispatcher, events);
}
/** Liars caught: only checks the player made, not the server's moves for an absent one. */
function countCaught(state, events, manual) {
    if (!manual)
        return;
    for (var i = 0; i < events.length; i++) {
        var e = events[i];
        if (e.t !== 'reveal' || e.truth)
            continue;
        var s = state.seats[e.seat];
        if (s && s.human && !s.left && !s.away)
            s.caught++;
    }
}
function endDeal(state, nk, logger, dispatcher, ctx) {
    var series = state.series;
    var deal = state.deal;
    var res = series.finishDeal(deal);
    logger.info('match deal_end match=%s deal=%d rounds=%d out=%s minus=%s', ctx.matchId, series.dealNo, deal.rounds, JSON.stringify(res.out), JSON.stringify(res.standings.map(function (s) { return [s.seat, s.minus]; })));
    for (var i = 0; i < res.out.length; i++)
        state.history.push({ t: 'eliminated', seat: res.out[i] });
    if (series.isOver())
        return finishTable(state, nk, logger, ctx);
    state.phase = 'interlude';
    state.phaseDue = state.tick + secTicks(state.cfg.interludeSec);
    state.result = { standings: res.standings, out: res.out, placements: series.placements(), prizes: {}, final: false };
    for (var k = 0; k < state.seats.length; k++)
        state.seats[k].ready = state.seats[k].bot || series.alive.indexOf(k) < 0;
    return [];
}
/** The moment, the player's own numbers and experience, the same for the final view and for «Игры». Call it only
 *  once the game is over: the moment holds cards nobody has seen. */
function resultExtra(state, own) {
    var extra = {};
    if (own < 0)
        return extra;
    if (state.progress[own])
        extra.progress = state.progress[own];
    if (state.kind !== 'public' || state.mode !== 'quick')
        return extra;
    if (state.moment)
        extra.moment = state.moment;
    var stats = state.personal.seats[own];
    if (stats)
        extra.personalStats = { passedBluffs: stats.passedBluffs, catches: stats.catches, maxPile: stats.maxPile };
    if (state.shots[own])
        extra.contracts = state.shots[own];
    return extra;
}
/** What the player of seat `me` keeps about this game in «Игры»; `placements` null while it runs.
 *  `prizes` = what each seat gets, bonuses (`awards`) included; a forfeit burns it. */
function gameRecord(state, matchId, me, placements, prizes, awards) {
    if (awards === void 0) { awards = {}; }
    var deal = state.deal;
    var players = state.seats.map(function (s, i) {
        var index = placements && state.mode === 'quick' ? dealIndex(state, i) : -1;
        var player = {
            name: s.name, avatar: s.avatar, place: placements ? placeOf(placements, i) : 0,
            minus: deal && index >= 0 ? deal.players[index].minus.length : -1, me: i === me, forfeit: s.forfeit,
            coins: s.forfeit ? 0 : prizes[i] || 0, seat: i,
        };
        if (placements && i !== me && (state.kind === 'public' || s.human)) {
            player.card = { cups: s.cups, level: s.level, title: s.title, respect: s.respect };
        }
        if (awards[i])
            player.awards = awards[i];
        return player;
    });
    var coins = state.seats[me].forfeit ? 0 : prizes[me] || 0;
    players.sort(function (a, b) { return a.place - b.place; });
    return {
        id: state.gameId, match: matchId, kind: state.kind, mode: state.mode, size: state.seats.length, fee: state.fee,
        started: state.startedAt, ended: placements ? state.endedAt || Date.now() : 0,
        place: placements ? placeOf(placements, me) : 0, coins: coins, forfeit: state.seats[me].forfeit, players: players,
    };
}
/** The chips and the result into everybody's «Игры», unseen until the client opens it (bc_game_seen); who is not looking at the table also gets a message in the app. */
function reportResults(state, placements, prizes, awards, nk, logger, ctx) {
    for (var i = 0; i < state.seats.length; i++) {
        var s = state.seats[i];
        if (!s.human)
            continue;
        // One player's storage failure never stops the others' results.
        try {
            var record = gameRecord(state, ctx.matchId, i, placements, prizes, awards);
            record.contacts = state.seats.map(function (player, seat) {
                return seat !== i && (state.kind === 'public' || player.human) ? player.id : '';
            });
            record.extra = resultExtra(state, i);
            record.seen = false;
            if (record.coins > 0) {
                var meta = { match: ctx.matchId, place: record.place, bonus: awardTotal(awards[i] || []) };
                if (!payAndSaveGame(nk, logger, s.id, record, meta)) {
                    holdPrize(state, s.id, record, meta, logger, ctx);
                    continue; // Not paid: no message of a prize.
                }
            }
            else {
                saveGame(nk, logger, s.id, record);
            }
            if (!isAtTable(state, s))
                notifyResult(nk, logger, ctx, s.id, record);
        }
        catch (e) {
            logger.error('match report_failed match=%s user=%s error=%s', ctx.matchId, s.id, String(e));
        }
    }
}
function notifyResult(nk, logger, ctx, userId, record) {
    try {
        nk.notificationSend(userId, 'game_result', {
            kind: record.kind, mode: record.mode, fee: record.fee, place: record.place, coins: record.coins, forfeit: record.forfeit,
        }, NOTIFY_GAME_RESULT, null, false);
    }
    catch (e) {
        logger.error('match notify_failed match=%s user=%s error=%s', ctx.matchId, userId, String(e));
    }
}
/** A prize the end could not pay: the table tries again (retryPrizes) and says nothing of it meanwhile. */
function holdPrize(state, userId, record, meta, logger, ctx) {
    state.payouts.push({ user: userId, game: record.id, record: record, meta: meta, since: state.tick, due: state.tick + secTicks(CONFIG.prizeRetrySec), parked: false });
    logger.warn('match prize_pending match=%s user=%s game=%s coins=%d', ctx.matchId, userId, record.id, record.coins);
}
/** «Контракты дня» of everybody at a finished free quick table, apart from the prizes: neither stops the other. */
function countContracts(state, placements, nk, logger, ctx) {
    if (state.kind !== 'public' || state.mode !== 'quick' || state.fee > 0 || !state.cfg.contracts)
        return;
    var deal = state.deal;
    for (var i = 0; i < state.seats.length; i++) {
        var s = state.seats[i];
        if (!s.human)
            continue;
        var facts = s.forfeit ? noFacts()
            : contractFacts(state.personal, i, placeOf(placements, i), state.seats.length, deal.players[deal.indexOfSeat(i)].minus.length === 0);
        var shot = applyContracts(nk, logger, s.id, state.gameId, state.endedAt, facts, contractPrices(state.cfg));
        if (shot) {
            state.shots[i] = shot;
            continue;
        }
        state.contracts.push({ user: s.id, game: state.gameId, seat: i, facts: facts, due: state.tick + secTicks(CONFIG.prizeRetrySec), parked: false });
        logger.warn('match contracts_pending match=%s user=%s game=%s', ctx.matchId, s.id, state.gameId);
    }
}
/** Contracts the end could not count: again (a repeat adds nothing: receipt), and into storage when it fails. */
function retryContracts(state, nk, logger, dispatcher, ctx) {
    if (state.contracts.length === 0)
        return;
    var counted = false;
    state.contracts = state.contracts.filter(function (c) {
        if (state.tick < c.due)
            return true;
        var shot = applyContracts(nk, logger, c.user, c.game, state.endedAt, c.facts, contractPrices(state.cfg));
        if (shot) {
            logger.info('match contracts_late match=%s user=%s game=%s', ctx.matchId, c.user, c.game);
            if (c.game === state.gameId)
                state.shots[c.seat] = shot;
            counted = true;
            if (c.parked)
                dropParkedContracts(nk, logger, c.user, c.game);
            return false;
        }
        if (!c.parked)
            c.parked = parkContracts(nk, logger, c.user, c.game, state.endedAt, c.facts);
        c.due = state.tick + secTicks(CONFIG.prizeRetrySec);
        return true;
    });
    if (counted)
        sendViews(state, dispatcher, []);
}
/** A game's experience or boards the end could not write: kept with what it gave, for retryProgress. */
function holdProgress(state, seat, parts, prestige, won, nk, logger, ctx) {
    var s = state.seats[seat];
    if (!state.progressPending)
        state.progressPending = [];
    var tournament = prizeTournament(state, s);
    state.progressPending.push({ tournament: tournament, user: s.id, game: state.gameId, seat: seat, who: { id: s.id, name: s.name, avatar: s.avatar, comparisons: s.comparisons },
        parts: parts, prestige: prestige, won: won, ended: state.endedAt, due: state.tick + secTicks(CONFIG.prizeRetrySec),
        parked: parkProgress(nk, logger, s, state.gameId, parts, prestige, state.endedAt, won, tournament, state.mode === 'series' ? state.fee : undefined) });
    logger.warn('match progress_pending match=%s user=%s game=%s', ctx.matchId, s.id, state.gameId);
}
/** Progress the end could not finish: again (a repeat adds nothing: receipt; boards are BEST of the totals),
 *  and into storage when it fails, so bc_profile finishes it even after the table closed. Told once saved. */
function retryProgress(state, nk, logger, dispatcher, ctx) {
    if (!state.progressPending || state.progressPending.length === 0)
        return;
    var told = false;
    state.progressPending = state.progressPending.filter(function (p) {
        if (state.tick < p.due)
            return true;
        var done = { saved: false, boards: false, shot: null };
        try {
            done = applyProgress(nk, logger, p.who, p.parts, p.prestige, p.game, p.ended, p.won, p.tournament, state.mode === 'series' ? state.fee : undefined);
        }
        catch (e) {
            logger.error('match progress_retry_failed match=%s user=%s game=%s error=%s', ctx.matchId, p.user, p.game, String(e));
        }
        if (done.shot && p.game === state.gameId && !state.progress[p.seat]) {
            state.progress[p.seat] = done.shot;
            told = true;
        }
        if (done.saved && done.boards) {
            logger.info('match progress_late match=%s user=%s game=%s', ctx.matchId, p.user, p.game);
            if (p.parked)
                dropParkedProgress(nk, logger, p.user, p.game);
            return false;
        }
        if (!p.parked)
            p.parked = parkProgress(nk, logger, p.who, p.game, p.parts, p.prestige, p.ended, p.won, p.tournament, state.mode === 'series' ? state.fee : undefined);
        p.due = state.tick + secTicks(CONFIG.prizeRetrySec);
        return true;
    });
    if (told)
        sendViews(state, dispatcher, []);
}
/** Whether this user's prize of the game on the table still waits for its payment. */
function prizeWaiting(state, userId) {
    return state.payouts.some(function (p) { return p.user === userId && p.game === state.gameId; });
}
/** A held prize, uncounted contracts or unsaved progress not yet in storage: the table must not close and lose it. */
function holdsPrizes(state) {
    return state.payouts.some(function (p) { return !p.parked; }) || state.contracts.some(function (c) { return !c.parked; })
        || (state.progressPending || []).some(function (p) { return !p.parked; });
}
/** Whoever deleted the account has nothing to be written to: storage refuses it for good, and the table would
 *  try and stay open for ever. Asked only when a retry is due; no answer = nobody is dropped. */
function dropDeletedPlayers(state, nk, logger, ctx) {
    var held = [];
    held = held.concat(state.payouts, state.contracts, state.progressPending || []);
    var ids = [];
    held.forEach(function (p) { if (state.tick >= p.due && ids.indexOf(p.user) < 0)
        ids.push(p.user); });
    if (ids.length === 0)
        return;
    var gone = [];
    try {
        var users = nk.usersGetId(ids);
        if (!users)
            return;
        var known = [];
        for (var i = 0; i < users.length; i++)
            known.push(users[i].userId);
        gone = ids.filter(function (id) { return known.indexOf(id) < 0; });
    }
    catch (e) {
        logger.warn('match users_read_failed match=%s error=%s', ctx.matchId, String(e));
    }
    if (gone.length === 0)
        return;
    var stays = function (p) { return gone.indexOf(p.user) < 0; };
    state.payouts = state.payouts.filter(stays);
    state.contracts = state.contracts.filter(stays);
    state.progressPending = (state.progressPending || []).filter(stays);
    gone.forEach(function (id) { logger.info('match pending_dropped match=%s user=%s reason=account_deleted', ctx.matchId, id); });
}
/** Pay held prizes again (a repeat pays nothing: receipt); keep one in storage when it fails, so it is
 *  paid later even if the table closes. Told to the player only once paid. */
function retryPrizes(state, nk, logger, dispatcher, ctx) {
    if (state.payouts.length === 0)
        return;
    var keep = [];
    var paid = false;
    for (var i = 0; i < state.payouts.length; i++) {
        var p = state.payouts[i];
        if (state.tick < p.due) {
            keep.push(p);
            continue;
        }
        if (payAndSaveGame(nk, logger, p.user, p.record, p.meta)) {
            logger.info('match prize_paid_late match=%s user=%s game=%s coins=%d', ctx.matchId, p.user, p.game, p.record.coins);
            paid = true;
            if (p.parked) {
                try {
                    nk.storageDelete([{ collection: PRIZE_PENDING, key: p.game, userId: p.user }]);
                }
                catch (e) {
                    logger.warn('match prize_unpark_failed match=%s user=%s game=%s error=%s', ctx.matchId, p.user, p.game, String(e));
                }
            }
            var seat = seatOfUser(state, p.user);
            if (seat < 0 || !isAtTable(state, state.seats[seat]))
                notifyResult(nk, logger, ctx, p.user, p.record);
            continue;
        }
        if (!p.parked) {
            try {
                parkPrize(nk, p.user, p.record, p.meta);
                p.parked = true;
                logger.warn('match prize_parked match=%s user=%s game=%s coins=%d', ctx.matchId, p.user, p.game, p.record.coins);
            }
            catch (e) {
                logger.error('match prize_park_failed match=%s user=%s game=%s error=%s', ctx.matchId, p.user, p.game, String(e));
            }
        }
        var prolonged = state.tick - p.since > secTicks(CONFIG.prizeRetrySlowAfterSec);
        p.due = state.tick + secTicks(prolonged ? 60 : CONFIG.prizeRetrySec);
        keep.push(p);
    }
    state.payouts = keep;
    if (paid)
        sendViews(state, dispatcher, []);
}
/** Placements, experience, prestige, prizes (public tables only; bots and players who left a running game get nothing),
 *  records for «Игры», recent players. */
function finishTable(state, nk, logger, ctx) {
    if (state.phase === 'finished')
        return [];
    state.endedAt = Date.now();
    var series = state.series;
    var placements = series.placements();
    compareSeats(state, placements);
    var prizes = prizesFor(placements, state.kind, state.mode, state.fee, state.size);
    // What the result shows: the prize of every place, a bot's too (bots look like players), 0 after a forfeit.
    var shown = {};
    var awards = {};
    var prestige = prestigeFor(placements, state.kind, state.fee, state.size);
    for (var i = 0; i < state.seats.length; i++) {
        var s = state.seats[i];
        var coins = prizes[i] || 0;
        shown[i] = s.forfeit ? 0 : coins;
        if ((!s.human || s.forfeit) && coins > 0)
            logger.info('match prize_burned match=%s seat=%d coins=%d', ctx.matchId, i, coins);
        var won = state.kind === 'public' && s.human
            ? !s.forfeit && !s.away && placements[0].length === 1 && placements[0][0] === i : undefined;
        if (s.forfeit) {
            if (won !== undefined && !applyProgress(nk, logger, s, [], 0, state.gameId, state.endedAt, won).boards)
                holdProgress(state, i, [], 0, won, nk, logger, ctx);
            continue;
        }
        finishAwards(state.awards, state.deal, i, CONFIG.awards);
        var earned = state.awards.seats[i] ? state.awards.seats[i].items : [];
        if (earned.length > 0) {
            awards[i] = earned;
            shown[i] += awardTotal(earned);
        }
        if (!s.human)
            continue; // Shown only: reportResults pays people alone.
        try {
            clearActiveMatch(nk, s.id, ctx.matchId);
        }
        catch (e) {
            logger.error('match active_clear_failed match=%s user=%s error=%s', ctx.matchId, s.id, String(e));
        }
        // An absent player keeps what the seat won, but earns no experience for the server's moves.
        var parts = s.away ? [] : xpParts(placements, i, s.caught);
        if (parts.length > 0 || prestige[i] > 0 || won !== undefined) {
            var done = { saved: false, boards: false, shot: null };
            try {
                done = applyProgress(nk, logger, s, parts, prestige[i] || 0, state.gameId, state.endedAt, won, prizeTournament(state, s), state.mode === 'series' ? state.fee : undefined);
                if (done.shot)
                    state.progress[i] = done.shot;
            }
            catch (e) {
                logger.error('match progress_failed match=%s user=%s error=%s', ctx.matchId, s.id, String(e));
            }
            if (!done.saved || !done.boards)
                holdProgress(state, i, parts, prestige[i] || 0, won, nk, logger, ctx);
        }
    }
    // Before reportResults: a legacy profile's count is derived from «Игры», which must not hold this game yet.
    if (state.kind === 'public' && state.mode === 'quick' && state.fee === 0) {
        for (var c = 0; c < state.seats.length; c++) {
            var cs = state.seats[c];
            if (!cs.human || cs.presence === null || cs.left || cs.forfeit)
                continue;
            try {
                addCompletedGame(nk, cs.id);
            }
            catch (e) {
                logger.error('match completed_failed match=%s user=%s error=%s', ctx.matchId, cs.id, String(e));
            }
        }
    }
    if (state.kind === 'public' && state.mode === 'series') {
        logger.info('cup finished fee=%d durationMs=%d rounds=%d humans=%d forfeits=%d', state.fee, state.endedAt - state.startedAt, series.dealNo, state.seats.filter(function (p) { return p.human; }).length, state.seats.filter(function (p) { return p.forfeit; }).length);
    }
    countContracts(state, placements, nk, logger, ctx); // First: the records keep what it gave. It never throws.
    reportResults(state, placements, shown, awards, nk, logger, ctx);
    var humans = humansSeated(state);
    for (var h = 0; h < humans.length; h++) {
        var others = humans.filter(function (o) { return o.id !== humans[h].id; })
            .map(function (o) { return { id: o.id, name: o.name, avatar: o.avatar, time: Date.now() }; });
        try {
            if (others.length > 0)
                addRecent(nk, humans[h].id, others);
        }
        catch (e) {
            logger.error('match recent_failed match=%s user=%s error=%s', ctx.matchId, humans[h].id, String(e));
        }
    }
    recordTable(nk, logger, state, true);
    state.phase = 'finished';
    state.phaseDue = state.tick + secTicks(state.cfg.finishedSec);
    state.rematch = newRematch(state);
    var last = series.lastResult;
    state.result = {
        standings: last ? last.standings : [], out: last ? last.out : [], placements: placements, prizes: shown, awards: awards, final: true,
    };
    logger.info('match finish match=%s placements=%s prizes=%s awards=%s', ctx.matchId, JSON.stringify(placements), JSON.stringify(shown), JSON.stringify(awards));
    return [];
}
function queueBotReactions(state, events) {
    for (var i = 0; i < events.length; i++) {
        var e = events[i];
        if (e.t !== 'reveal' || e.loser === undefined)
            continue;
        var checker = state.seats[e.seat];
        var loser = state.seats[e.loser];
        if (checker && checker.bot && !checker.human && state.rng.next() < state.cfg.botReactChance) {
            // phrase 4 «Блефуешь!» when catching, emoji 4 😎 when the check went wrong.
            state.reactQueue.push(e.truth
                ? { due: state.tick + botDelay(state, 1, 3), seat: e.seat, kind: 'emoji', id: 2, target: -1 }
                : { due: state.tick + botDelay(state, 1, 3), seat: e.seat, kind: 'phrase', id: 4, target: -1 });
        }
        else if (loser && loser.bot && !loser.human && (e.count || 0) >= 8 && state.rng.next() < state.cfg.botReactChance) {
            state.reactQueue.push({ due: state.tick + botDelay(state, 1, 3), seat: e.loser, kind: 'emoji', id: 2, target: -1 });
        }
    }
}
// ---------------------------------------------------------------- intents
function handleMessage(state, m, nk, logger, dispatcher, ctx) {
    var data = {};
    try {
        var text = nk.binaryToString(m.data);
        data = text ? JSON.parse(text) : {};
    }
    catch (e) {
        sendError(dispatcher, m.sender, 'bad_payload');
        return;
    }
    var own = seatOfUser(state, m.sender.userId);
    // Who left the table and came back only watches: a bot plays that seat.
    var seat = own >= 0 && state.seats[own].left ? -1 : own;
    var isHost = state.kind === 'friends' && m.sender.userId === state.host;
    logger.debug('match intent match=%s user=%s seat=%d op=%d', ctx.matchId, m.sender.userId, seat, m.opCode);
    switch (m.opCode) {
        case OP_PLAY:
        case OP_CHECK:
            handleMove(state, seat, m, data, nk, logger, dispatcher, ctx);
            return;
        case OP_REACT:
            handleReact(state, seat, m.sender, data, nk, logger, dispatcher, ctx);
            return;
        case OP_BACK:
            if (seat >= 0 && state.seats[seat].away) {
                state.seats[seat].away = false;
                state.seats[seat].skips = 0;
                logger.info('match back match=%s seat=%d', ctx.matchId, seat);
                scheduleTurn(state);
                sendViews(state, dispatcher, []);
            }
            return;
        case OP_LEAVE:
            leaveTable(state, m.sender, nk, logger, dispatcher, ctx, true);
            return;
        case OP_CONFIG:
            if (!isHost || state.phase !== 'waiting')
                return sendError(dispatcher, m.sender, 'not_host');
            if (data.mode === 'quick' || data.mode === 'series')
                state.mode = data.mode;
            if (CONFIG.roomSizes.indexOf(data.size) >= 0 && data.size >= state.seats.length)
                state.size = data.size;
            if (CONFIG.roomTimers.indexOf(data.timer) >= 0)
                state.timer = data.timer;
            sendViews(state, dispatcher, []);
            return;
        case OP_ADD_BOT:
            if (!isHost || state.phase !== 'waiting')
                return sendError(dispatcher, m.sender, 'not_host');
            if (state.seats.length >= state.size)
                return sendError(dispatcher, m.sender, 'room_full');
            state.seats.push(newBot(state, nk));
            sendViews(state, dispatcher, []);
            return;
        case OP_REMOVE_BOT:
            if (!isHost || state.phase !== 'waiting')
                return sendError(dispatcher, m.sender, 'not_host');
            var b = Number(data.seat);
            if (state.seats[b] && state.seats[b].bot && !state.seats[b].human)
                state.seats.splice(b, 1);
            sendViews(state, dispatcher, []);
            return;
        case OP_START:
            if (!isHost || state.phase !== 'waiting')
                return sendError(dispatcher, m.sender, 'not_host');
            if (state.seats.length < CONFIG.minSeats)
                return sendError(dispatcher, m.sender, 'need_players');
            sendViews(state, dispatcher, startTable(state, nk, logger, dispatcher, ctx));
            return;
        case OP_RESPECT:
            giveRespect(state, own, Number(data.seat), nk, logger, ctx);
            return;
        case OP_AGAIN:
            if (state.kind === 'friends' && state.phase === 'finished') {
                resetRoom(state, nk, logger);
                logger.info('match again match=%s seats=%d', ctx.matchId, state.seats.length);
                sendViews(state, dispatcher, []);
            }
            return;
        case OP_REMATCH:
            voteRematch(state, seat, m.sender, data, nk, logger, dispatcher, ctx);
            return;
        case OP_NEXT:
            if (state.phase === 'interlude' && seat >= 0) {
                state.seats[seat].ready = true;
                sendViews(state, dispatcher, []);
            }
            return;
    }
}
function handleMove(state, seat, m, data, nk, logger, dispatcher, ctx) {
    var deal = state.deal;
    if (state.phase !== 'playing' || !deal || seat < 0)
        return sendError(dispatcher, m.sender, 'bad_phase');
    var index = deal.indexOfSeat(seat);
    if (index < 0 || index !== deal.actor)
        return sendError(dispatcher, m.sender, 'not_your_turn');
    if (state.seats[seat].away)
        return sendError(dispatcher, m.sender, 'away');
    var err;
    if (m.opCode === OP_PLAY) {
        var cards = Array.isArray(data.cards) ? data.cards.map(Number) : [];
        err = deal.play(index, cards, Number(data.rank));
        logger.info('match move match=%s seat=%d kind=%s count=%d claim=%d err=%s', ctx.matchId, seat, deal.phase === 'reply' && err === '' && deal.packets.length === 1 ? 'open' : 'play', cards.length, deal.rank, err || 'ok');
    }
    else {
        err = deal.check(index, Number(data.index));
        logger.info('match check match=%s seat=%d pick=%d err=%s', ctx.matchId, seat, Number(data.index), err || 'ok');
    }
    if (err)
        return sendError(dispatcher, m.sender, err);
    state.seats[seat].skips = 0;
    afterAction(state, nk, logger, dispatcher, ctx, true);
}
function handleReact(state, seat, sender, data, nk, logger, dispatcher, ctx) {
    if (seat < 0)
        return;
    var kind = String(data.kind);
    var id = Number(data.id);
    var reward = reactionReward(kind, id);
    if (reward === null)
        return sendError(dispatcher, sender, 'bad_reaction');
    var s = state.seats[seat];
    var now = state.tick;
    var windowTicks = secTicks(state.cfg.reactWindowSec);
    s.reacts = s.reacts.filter(function (t) { return now - t < windowTicks; });
    var lastAt = s.reacts.length ? s.reacts[s.reacts.length - 1] : -1000000;
    if (now - lastAt < secTicks(state.cfg.reactGapSec) || s.reacts.length >= state.cfg.reactMax)
        return sendError(dispatcher, sender, 'reaction_rate');
    s.reacts.push(now);
    var target = kind === 'throw' ? Number(data.target) : -1;
    if (kind === 'throw' && (!state.seats[target] || target === seat))
        return sendError(dispatcher, sender, 'bad_target');
    if (reward && !mayReact(s, reward, nk, logger)) {
        logger.info('match reaction_locked match=%s seat=%d reward=%s', ctx.matchId, seat, reward);
        return sendError(dispatcher, sender, 'reaction_locked');
    }
    broadcastReaction(state, dispatcher, seat, kind, id, target);
}
/** The sender owns the prize that opens this reaction. One not known here may have been given since the game began
 *  (on another device): it is looked up once more, as often as the pause between reactions allows. */
function mayReact(seat, reward, nk, logger) {
    if (seat.reactions && seat.reactions.indexOf(reward) >= 0)
        return true;
    try {
        var obj = readObject(nk, seat.id, LEVEL_ITEMS_KEY);
        seat.reactions = ownedReactions(rewardsBox(obj && obj.value).items).concat(passReactions(nk, seat.id));
    }
    catch (e) {
        logger.warn('match reactions_unknown user=%s error=%s', seat.id, String(e));
        return false;
    }
    return seat.reactions.indexOf(reward) >= 0;
}
function broadcastReaction(state, dispatcher, seat, kind, id, target) {
    var presences = connectedHumans(state).map(function (s) { return s.presence; })
        .concat(state.watchers.map(function (w) { return w.presence; }));
    if (presences.length)
        dispatcher.broadcastMessage(OP_REACTION, JSON.stringify({ seat: seat, kind: kind, id: id, target: target }), presences);
}
function giveRespect(state, seat, target, nk, logger, ctx) {
    if (state.phase !== 'finished' || seat < 0 || target === seat || !state.seats[target])
        return;
    var giver = state.seats[seat];
    var to = state.seats[target];
    if (giver.respected.indexOf(to.id) >= 0)
        return;
    giver.respected.push(to.id);
    to.respect++;
    if (to.human)
        updateProfile(nk, to.id, function (p) { p.respect++; });
    logger.info('match respect match=%s from=%d to=%d', ctx.matchId, seat, target);
}
/** Friends room «Ещё раз»: same company back to the room, queued friends take free seats. */
function resetRoom(state, nk, logger) {
    state.seats = state.seats.filter(function (s) { return !s.human || (!s.left && s.presence !== null); });
    for (var i = 0; i < state.seats.length; i++) {
        var s = state.seats[i];
        s.away = false;
        s.skips = 0;
        s.ready = false;
        s.respected = [];
    }
    // Keep seated players first, then waiting friends, then fill remaining places with existing bots.
    var bots = state.seats.filter(function (s) { return !s.human; });
    var excess = Math.min(bots.length, Math.max(0, state.seats.length + state.watchers.length - state.size));
    if (excess)
        state.seats = state.seats.filter(function (s) { return s.human || excess-- <= 0; });
    while (state.watchers.length > 0 && state.seats.length < state.size) {
        var w = state.watchers.shift();
        state.seats.push(humanSeat(nk, logger, w.id, w.presence));
    }
    // The host may have left during the game: somebody has to be able to start the next one.
    var humans = humansSeated(state);
    if (humans.length > 0 && !humans.some(function (s) { return s.id === state.host; }))
        state.host = humans[0].id;
    state.phase = 'waiting';
    state.deal = null;
    state.series = null;
    state.result = null;
    state.history = [];
}
/** «Выйти» / «Покинуть стол» / «Сдаться» in a running game. A bot plays the cards still in the hand;
 *  the result reaches the player later («Игры»). See leaveCost for what is lost. */
function quitGame(state, seat, nk, logger, ctx) {
    var s = state.seats[seat];
    var cost = leaveCost(state, seat);
    s.left = true;
    s.bot = true;
    s.exitKind = cost;
    s.forfeit = cost !== 'free';
    s.presence = null;
    clearActiveMatch(nk, s.id, ctx.matchId);
    logger.info('match left match=%s seat=%d cost=%s fee=%d', ctx.matchId, seat, cost, s.paid);
    if (cost !== 'surrender') {
        scheduleTurnIfActor(state, seat);
        return [];
    }
    var series = state.series;
    series.surrender(seat);
    s.ready = true;
    state.history.push({ t: 'surrender', seat: seat });
    if (series.isOver())
        return finishTable(state, nk, logger, ctx);
    if (state.result)
        state.result.placements = series.placements();
    scheduleTurnIfActor(state, seat);
    return [];
}
/** Leave: in the lobby the seat frees (paid fee back); a voluntary one in a game ends it for the
 *  player (quitGame); a lost connection keeps the seat. */
function leaveTable(state, presence, nk, logger, dispatcher, ctx, voluntary) {
    state.watchers = state.watchers.filter(function (w) { return w.presence.sessionId !== presence.sessionId; });
    var seat = seatOfUser(state, presence.userId);
    if (seat < 0 || state.seats[seat].left)
        return;
    var s = state.seats[seat];
    var events = [];
    if (s.presence && s.presence.sessionId !== presence.sessionId)
        return;
    if (state.phase === 'waiting' && state.reserved && !voluntary) {
        s.presence = null; // Agreed to this game: the seat waits for the way back.
        logger.info('match reserved_lost match=%s seat=%d', ctx.matchId, seat);
    }
    else if (state.phase === 'waiting') {
        if (state.reserved)
            clearActiveMatch(nk, s.id, ctx.matchId);
        if (s.paid > 0) {
            try {
                changeChips(nk, logger, s.id, s.paid, 'fee_refund', { match: ctx.matchId });
            }
            catch (e) {
                logger.error('match refund_failed user=%s error=%s', s.id, String(e));
            }
        }
        if (s.queuedAt)
            recordCancellation(nk, logger, s, state, voluntary);
        state.seats.splice(seat, 1);
        if (state.kind === 'friends' && s.id === state.host) {
            var next = humansSeated(state);
            state.host = next.length ? next[0].id : '';
        }
        logger.info('match seat_free match=%s user=%s', ctx.matchId, s.id);
    }
    else if (voluntary && state.phase !== 'finished') {
        events = quitGame(state, seat, nk, logger, ctx);
    }
    else {
        s.presence = null;
        if (!voluntary && state.phase !== 'finished')
            s.lostLink = true;
        dropRematchVote(state, s.id);
        if (voluntary)
            clearActiveMatch(nk, s.id, ctx.matchId);
        logger.info('match disconnect match=%s seat=%d', ctx.matchId, seat);
        scheduleTurnIfActor(state, seat);
    }
    updateLabel(state, dispatcher);
    sendViews(state, dispatcher, events);
}
function scheduleTurnIfActor(state, seat) {
    var deal = state.deal;
    if (state.phase === 'playing' && deal && (deal.phase === 'open' || deal.phase === 'reply') && deal.players[deal.actor].seat === seat) {
        scheduleTurn(state);
    }
}
// ---------------------------------------------------------------- handler
var matchInit = function (ctx, logger, nk, params) {
    var kind = String(params.kind || 'public');
    var mode = params.mode === 'series' ? 'series' : 'quick';
    var fee = Number(params.fee || 0);
    if (kind === 'public' && fee > 0)
        mode = 'series';
    var size = kind === 'public' ? publicSizeFor(mode, params.size) || CONFIG.defaultSeats[mode] : CONFIG.roomSizes.indexOf(Number(params.size)) >= 0 ? Number(params.size) : CONFIG.roomSizes[0];
    var tuning = loadTuning(ctx, nk, logger);
    var reserved = kind === 'public' ? reservedUsers(params) : [];
    var state = {
        kind: kind, mode: mode, fee: fee,
        size: size,
        timer: kind === 'public' ? tuning.values.turnSec : CONFIG.roomTimers[0],
        phase: 'waiting', seats: reserved.map(function (id) { return humanSeat(nk, logger, id, null); }), watchers: [], host: String(params.host || ''), code: String(params.code || ''),
        company: String(params.company || ''),
        searchDeadline: reserved.length > 0 ? secTicks(CONFIG.rematchJoinSec) : 0, series: null, deal: null, rng: new SeedRng(cryptoSeed(nk)), seed: 0, gameId: '', startedAt: 0, endedAt: 0,
        actDue: 0, turnDeadline: 0, turnStarted: 0, revealDue: 0, phaseDue: 0, emptySince: 0,
        history: [], result: null, moment: null, personal: newPersonal(), awards: newAwards(0), reactQueue: [], payouts: [], shots: {}, contracts: [], progress: {}, progressPending: [], rematch: null, reserved: reserved.length > 0, label: '', tick: 0, cfg: tuning.values,
    };
    state.label = JSON.stringify({ k: kind, m: mode, s: size, f: fee, o: kind === 'public' && !state.reserved ? 1 : 0, u: reserved });
    logger.info('match init kind=%s mode=%s size=%d fee=%d code=%s tuning=%s', kind, mode, size, fee, state.code, JSON.stringify(tuning.overrides));
    return { state: state, tickRate: CONFIG.tickRate, label: state.label };
};
var matchJoinAttempt = function (ctx, logger, nk, dispatcher, tick, state, presence) {
    state = rehydrate(state);
    var own = seatOfUser(state, presence.userId);
    if (own >= 0) {
        var left = state.seats[own].left && !mayWatch(state.seats[own]);
        return { state: state, accept: !left, rejectMessage: left ? 'left_early' : '' };
    }
    if (state.kind === 'public') {
        if (state.reserved || state.phase !== 'waiting' || state.seats.length >= state.size)
            return { state: state, accept: false, rejectMessage: 'table_full' };
        if (state.fee > 0 && chipsOf(nk, presence.userId) < state.fee)
            return { state: state, accept: false, rejectMessage: 'not_enough_chips' };
    }
    return { state: state, accept: true };
};
var matchJoin = function (ctx, logger, nk, dispatcher, tick, state, presences) {
    state = rehydrate(state);
    state.tick = tick;
    for (var i = 0; i < presences.length; i++) {
        var p = presences[i];
        var seat = seatOfUser(state, p.userId);
        if (seat >= 0) {
            var s = state.seats[seat];
            if (s.left) {
                // Left the table on purpose: the bot keeps the seat, the player only watches (if allowed).
                if (!mayWatch(s)) {
                    dispatcher.matchKick([p]);
                    continue;
                }
                state.watchers.push({ id: p.userId, name: s.name, presence: p });
                continue;
            }
            s.presence = p;
            dropRematchVote(state, s.id); // Agreed before the connection was lost: that is not a yes now.
            refreshLook(nk, logger, s);
            logger.info('match rejoin match=%s seat=%d', ctx.matchId, seat);
            scheduleTurnIfActor(state, seat);
            continue;
        }
        if (state.phase === 'waiting' && state.seats.length < state.size) {
            var ns = humanSeat(nk, logger, p.userId, p);
            if (state.kind === 'public' && state.fee > 0) {
                try {
                    changeChips(nk, logger, p.userId, -state.fee, 'table_fee', { match: ctx.matchId });
                    ns.paid = state.fee;
                }
                catch (e) {
                    sendError(dispatcher, p, 'not_enough_chips');
                    dispatcher.matchKick([p]);
                    continue;
                }
            }
            if (state.kind === 'friends' && !state.host)
                state.host = p.userId;
            if (state.kind === 'public' && !state.reserved)
                ns.queuedAt = Date.now();
            state.seats.push(ns);
            if (state.kind === 'public' && state.searchDeadline === 0)
                state.searchDeadline = tick + secTicks(state.cfg.searchSec);
            logger.info('match seat match=%s user=%s seat=%d paid=%d', ctx.matchId, p.userId, state.seats.length - 1, ns.paid);
        }
        else {
            state.watchers.push({ id: p.userId, name: displayNameOf(nk, p.userId), presence: p });
            logger.info('match watcher match=%s user=%s', ctx.matchId, p.userId);
        }
    }
    var events = [];
    if (state.phase === 'waiting' && state.kind === 'public' && (state.reserved ? everybodyCame(state) : state.seats.length >= state.size)) {
        events = startTable(state, nk, logger, dispatcher, ctx);
    }
    updateLabel(state, dispatcher);
    sendViews(state, dispatcher, events);
    return { state: state };
};
var matchLeave = function (ctx, logger, nk, dispatcher, tick, state, presences) {
    state = rehydrate(state);
    state.tick = tick;
    for (var i = 0; i < presences.length; i++)
        leaveTable(state, presences[i], nk, logger, dispatcher, ctx, false);
    return { state: state };
};
var matchLoop = function (ctx, logger, nk, dispatcher, tick, state, messages) {
    state = rehydrate(state);
    state.tick = tick;
    for (var i = 0; i < messages.length; i++)
        handleMessage(state, messages[i], nk, logger, dispatcher, ctx);
    var anyone = anyoneAtTable(state);
    if (!anyone) {
        if (state.emptySince === 0)
            state.emptySince = tick;
    }
    else {
        state.emptySince = 0;
    }
    // Reactions of bots, after a human-like pause.
    var due = state.reactQueue.filter(function (r) { return r.due <= tick; });
    state.reactQueue = state.reactQueue.filter(function (r) { return r.due > tick; });
    for (var q = 0; q < due.length; q++)
        broadcastReaction(state, dispatcher, due[q].seat, due[q].kind, due[q].id, due[q].target);
    stepRematch(state, nk, logger, dispatcher, ctx);
    dropDeletedPlayers(state, nk, logger, ctx);
    retryPrizes(state, nk, logger, dispatcher, ctx);
    retryContracts(state, nk, logger, dispatcher, ctx);
    retryProgress(state, nk, logger, dispatcher, ctx);
    // A prize not yet paid nor kept in storage lives only here: the table stays until it is one or the other.
    var holding = holdsPrizes(state);
    switch (state.phase) {
        case 'waiting':
            if (state.kind === 'public' && !state.reserved && tick < state.searchDeadline)
                updateLabel(state, dispatcher);
            // A new table waits for its first player; an abandoned lobby closes.
            if (!state.reserved && !holding && !anyone && state.emptySince > 0 && tick - state.emptySince > secTicks(state.cfg.emptyRoomSec))
                return null;
            if (state.kind === 'public' && (state.reserved || state.seats.length > 0) && state.searchDeadline > 0
                && (tick >= state.searchDeadline || (state.reserved && anyone && everybodyCame(state)))) {
                if (state.reserved && connectedHumans(state).length < 2) {
                    connectedHumans(state).forEach(function (s) {
                        sendError(dispatcher, s.presence, 'rematch_empty');
                    });
                    state.seats.forEach(function (s) { clearActiveMatch(nk, s.id, ctx.matchId); });
                    logger.info('rematch too_few match=%s seats=%d', ctx.matchId, state.seats.length);
                    return null;
                }
                sendViews(state, dispatcher, startTable(state, nk, logger, dispatcher, ctx));
                updateLabel(state, dispatcher);
            }
            break;
        case 'playing':
            loopPlaying(state, nk, logger, dispatcher, ctx);
            break;
        case 'interlude':
            var alive = state.series.alive;
            var allReady = state.seats.every(function (s, k) { return s.ready || s.presence === null || alive.indexOf(k) < 0; });
            if (tick >= state.phaseDue || allReady || !anyone) {
                sendViews(state, dispatcher, beginDeal(state, logger, ctx));
            }
            break;
        case 'finished':
            if (holding)
                break;
            if (state.kind === 'friends') {
                if (!anyone && tick - state.emptySince > secTicks(state.cfg.emptyRoomSec))
                    return null;
            }
            else if (tick >= state.phaseDue || (!anyone && tick - state.emptySince > secTicks(2))) {
                return null;
            }
            break;
    }
    return { state: state };
};
function loopPlaying(state, nk, logger, dispatcher, ctx) {
    var deal = state.deal;
    var tick = state.tick;
    if (deal.phase === 'reveal') {
        if (state.revealDue > 0 && tick >= state.revealDue) {
            deal.settle();
            state.series.stopIfDecided(deal);
            afterAction(state, nk, logger, dispatcher, ctx);
        }
        return;
    }
    if (deal.phase !== 'open' && deal.phase !== 'reply')
        return;
    var seatIndex = deal.players[deal.actor].seat;
    var seat = state.seats[seatIndex];
    if (state.actDue > 0 && tick >= state.actDue) {
        botAct(deal, BOT_STYLES[seat.style % BOT_STYLES.length], state.rng, isTableBot(seat) ? state.botLevel : 0);
        logger.info('match auto match=%s seat=%d reason=%s', ctx.matchId, seatIndex, seat.bot ? 'bot' : seat.away ? 'away' : 'offline');
        afterAction(state, nk, logger, dispatcher, ctx);
        return;
    }
    if (state.turnDeadline > 0 && tick >= state.turnDeadline) {
        seat.skips++;
        if (seat.skips >= state.cfg.awaySkips)
            seat.away = true;
        logger.info('match timeout match=%s seat=%d skips=%d away=%s', ctx.matchId, seatIndex, seat.skips, String(seat.away));
        botAct(deal, BOT_STYLES[0], state.rng);
        afterAction(state, nk, logger, dispatcher, ctx);
    }
}
var matchTerminate = function (ctx, logger, nk, dispatcher, tick, state) {
    state = rehydrate(state);
    if (state.code)
        clearRoomMatch(nk, state.code, ctx.matchId);
    for (var i = 0; i < state.seats.length; i++) {
        if (state.seats[i].human)
            clearActiveMatch(nk, state.seats[i].id, ctx.matchId);
    }
    logger.info('match terminate match=%s phase=%s', ctx.matchId, state.phase);
    return { state: state };
};
/** Signals: `seated:<userId>` → "yes" while that player still has a seat (rejoin after restart);
 *  `game:<gameId>:<userId>` → what the player can do in that running game: "seated" | "watch" |
 *  "playing" (left early: no way back, the result comes later) | "gone". */
var matchSignal = function (ctx, logger, nk, dispatcher, tick, state, data) {
    state = rehydrate(state);
    if (data === 'refresh_company' && state.kind === 'friends' && state.code) {
        var row = nk.storageRead([{ collection: ROOM_CODES, key: state.code, userId: SYSTEM_USER }])[0];
        if (row && row.value.matchId === ctx.matchId && row.value.company) {
            state.company = row.value.company;
            if (state.phase === 'waiting') {
                if (row.value.size > state.size && CONFIG.roomSizes.indexOf(row.value.size) >= 0) {
                    state.size = row.value.size;
                    updateLabel(state, dispatcher);
                }
                sendViews(state, dispatcher, []);
            }
        }
        return { state: state, data: '' };
    }
    var parts = String(data).split(':');
    if (parts[0] === 'seated') {
        var seat = seatOfUser(state, parts[1]);
        var ok = seat >= 0 && !state.seats[seat].left && state.phase !== 'finished';
        return { state: state, data: ok ? 'yes' : 'no' };
    }
    if (parts[0] === 'game') {
        var own = seatOfUser(state, parts[2]);
        var running = state.gameId === parts[1] && (state.phase === 'playing' || state.phase === 'interlude');
        if (!running || own < 0)
            return { state: state, data: 'gone' };
        var s = state.seats[own];
        return { state: state, data: !s.left ? 'seated' : mayWatch(s) ? 'watch' : 'playing' };
    }
    return { state: state, data: '' };
};
// «Реванш»: the people of a finished free public quick game gather for one more, together. The old table only
// collects the votes; the game itself is a new match with seats kept for those who agreed, so the result, the
// held prizes and the respect of the old one stay as they were for everybody else.
function newRematch(state) {
    if (state.kind !== 'public' || state.mode !== 'quick' || state.fee !== 0 || !(state.cfg.rematchSec > 0))
        return null;
    var players = state.seats.filter(function (s) { return s.human && !s.left && !s.forfeit && !s.away; }).map(function (s) { return s.id; });
    return { phase: 'idle', players: players, votes: [], due: 0, match: '', missed: [] };
}
/** Who can still say yes or no: in the right to vote and at the table now. */
function rematchCandidates(state) {
    var r = state.rematch;
    if (!r)
        return [];
    return state.seats.filter(function (s) {
        return s.human && !s.left && s.presence !== null && r.players.indexOf(s.id) >= 0;
    }).map(function (s) { return s.id; });
}
function rematchTimeLeft(state) {
    return state.phaseDue - state.tick;
}
function mayOpenRematch(state) {
    return rematchTimeLeft(state) >= secTicks(CONFIG.rematchMinLeftSec) && rematchCandidates(state).length >= 2;
}
/** The gathering as the player of `seat` may know it: only who agreed, never how many people there are, who said
 *  no or who is a bot. */
function rematchFor(state, seat) {
    var none = { game: state.gameId, state: 'none' };
    var r = state.rematch;
    if (state.phase !== 'finished' || !r || seat < 0)
        return none;
    var id = state.seats[seat].id;
    if (r.players.indexOf(id) < 0 || !state.seats[seat].human)
        return none;
    if (r.phase === 'idle')
        return mayOpenRematch(state) ? { game: state.gameId, state: 'offer' } : none;
    var mine = r.votes.indexOf(id) >= 0;
    var seats = r.votes.map(function (v) { return seatOfUser(state, v); });
    if (r.phase === 'started' && mine)
        return { game: state.gameId, state: 'started', match: r.match, voted: true, seats: seats };
    if (r.phase === 'open') {
        return {
            game: state.gameId, state: 'open', voted: mine, seats: seats, total: state.cfg.rematchSec,
            left: Math.max(0, r.due - state.tick) / CONFIG.tickRate,
        };
    }
    return { game: state.gameId, state: 'closed', missed: r.missed.indexOf(id) >= 0 || undefined };
}
/** A message of its own, not a new view: nothing on the result screen has to be drawn again. */
function sendRematch(state, dispatcher, actor, request) {
    if (actor === void 0) { actor = -1; }
    if (!state.rematch)
        return;
    for (var i = 0; i < state.seats.length; i++) {
        var s = state.seats[i];
        if (!s.human || s.presence === null || state.rematch.players.indexOf(s.id) < 0)
            continue;
        var info = rematchFor(state, i);
        if (i === actor && typeof request === 'number')
            info.ack = request;
        dispatcher.broadcastMessage(OP_REMATCH_STATE, JSON.stringify(info), [s.presence]);
    }
}
/** The account plays at another living table right now (a second device): it cannot be carried to a third. */
function playsElsewhere(nk, logger, userId, matchId) {
    try {
        var active = activeMatchOf(nk, userId);
        return active !== '' && active !== matchId && nk.matchGet(active) !== null;
    }
    catch (e) {
        logger.warn('rematch active_read_failed user=%s error=%s', userId, String(e));
        return true; // Not known: rather no rematch than two games at once.
    }
}
/** OP_REMATCH {game, on}: the own vote, given or taken back. */
function voteRematch(state, seat, sender, data, nk, logger, dispatcher, ctx) {
    var r = state.rematch;
    var s = seat >= 0 ? state.seats[seat] : null;
    // Only the session that holds the seat now: an older device of the same account speaks for nobody.
    if (state.phase !== 'finished' || !r || !s || !data || data.game !== state.gameId || typeof data.on !== 'boolean'
        || !s.presence || s.presence.sessionId !== sender.sessionId || r.players.indexOf(s.id) < 0) {
        return sendError(dispatcher, sender, 'rematch_closed');
    }
    var at = r.votes.indexOf(s.id);
    var gathering = r.phase === 'open' && state.tick < r.due;
    if (data.on && at < 0 && (gathering || (r.phase === 'idle' && mayOpenRematch(state)))) {
        if (playsElsewhere(nk, logger, s.id, ctx.matchId))
            return sendError(dispatcher, sender, 'rematch_closed');
        if (r.phase === 'idle') {
            r.phase = 'open';
            r.due = state.tick + Math.min(secTicks(state.cfg.rematchSec), rematchTimeLeft(state));
            logger.info('rematch open match=%s game=%s seat=%d ticks=%d', ctx.matchId, state.gameId, seat, r.due - state.tick);
        }
        r.votes.push(s.id);
        logger.info('rematch vote match=%s seat=%d votes=%d', ctx.matchId, seat, r.votes.length);
        sendRematch(state, dispatcher);
    }
    else if (!data.on && at >= 0 && gathering) {
        logger.info('rematch cancel match=%s seat=%d', ctx.matchId, seat);
        dropRematchVote(state, s.id);
        sendRematch(state, dispatcher, seat, data.request);
    }
    else {
        // A repeat, or too late: the answer is how things stand (for who was carried over, the new match).
        var answer = rematchFor(state, seat);
        if (!data.on && typeof data.request === 'number')
            answer.ack = data.request;
        dispatcher.broadcastMessage(OP_REMATCH_STATE, JSON.stringify(answer), [sender]);
    }
}
/** The vote of who left, lost the connection or came back as a new session. Nothing brings it back but a new tap. */
function dropRematchVote(state, userId) {
    var r = state.rematch;
    if (!r || r.phase !== 'open')
        return;
    r.votes = r.votes.filter(function (v) { return v !== userId; });
    if (r.votes.length === 0)
        r.phase = 'closed';
}
function closeRematch(state, reason, logger, dispatcher, ctx) {
    var r = state.rematch;
    r.phase = 'closed';
    r.missed = r.votes;
    r.votes = [];
    logger.info('rematch closed match=%s reason=%s waited=%d', ctx.matchId, reason, r.missed.length);
    sendRematch(state, dispatcher);
}
/** Every tick of a finished table, after the messages: starts, waits or gives up. */
function stepRematch(state, nk, logger, dispatcher, ctx) {
    var r = state.rematch;
    if (!r || state.phase !== 'finished')
        return;
    if (r.phase === 'idle' && rematchTimeLeft(state) < secTicks(CONFIG.rematchMinLeftSec))
        closeRematch(state, 'table_closing', logger, dispatcher, ctx);
    if (r.phase !== 'open')
        return;
    var here = rematchCandidates(state);
    if (here.length < 2)
        return closeRematch(state, 'alone', logger, dispatcher, ctx);
    if (state.tick < r.due && r.votes.length < here.length)
        return;
    if (r.votes.length < 2)
        return closeRematch(state, 'timeout', logger, dispatcher, ctx);
    startRematch(state, r, nk, logger, dispatcher, ctx);
}
/** One new match for all who agreed. `started` is final: a repeat can only learn its id. */
function startRematch(state, r, nk, logger, dispatcher, ctx) {
    if (r.votes.some(function (id) { return playsElsewhere(nk, logger, id, ctx.matchId); })) {
        return closeRematch(state, 'plays_elsewhere', logger, dispatcher, ctx);
    }
    try {
        r.match = nk.matchCreate(MATCH_MODULE, { kind: 'public', mode: state.mode, size: state.size, fee: 0, rematch: JSON.stringify(r.votes) });
    }
    catch (e) {
        logger.warn('rematch create_failed match=%s error=%s', ctx.matchId, String(e));
        return closeRematch(state, 'create_failed', logger, dispatcher, ctx);
    }
    r.phase = 'started';
    r.votes.forEach(function (id) {
        try {
            setActiveMatch(nk, id, r.match); // Who loses the connection right now comes back to this game.
        }
        catch (e) {
            logger.warn('rematch active_failed match=%s user=%s error=%s', r.match, id, String(e));
        }
    });
    logger.info('rematch start match=%s next=%s size=%d votes=%d', ctx.matchId, r.match, state.size, r.votes.length);
    sendRematch(state, dispatcher);
}
// ---------------------------------------------------------------- the new table
/** Users a new match keeps its seats for; [] = an ordinary table. */
function reservedUsers(params) {
    if (!params.rematch)
        return [];
    var ids = JSON.parse(String(params.rematch));
    return Array.isArray(ids) ? ids.map(String) : [];
}
function everybodyCame(state) {
    return connectedHumans(state).length >= 2 && state.seats.every(function (s) { return !s.human || s.presence !== null; });
}
// RPCs of the lobby (concept/design catalog): profile, tables, friends rooms and companies,
// friends, report / block, account (leaderboards: leaders.ts). Payloads are JSON; errors come back as {error}.
var NOTIFY_ROOM_INVITE = 100;
/** A game the player left has finished: its place and chips. */
var NOTIFY_GAME_RESULT = 101;
var NOTIFY_COMPANY = 102;
function ok(value) {
    return JSON.stringify(value);
}
function fail(code) {
    return JSON.stringify({ error: code });
}
/** JSON with every non-ASCII character escaped: admin tools read it through ssh and PowerShell,
 *  whose code pages would garble Cyrillic. */
function asciiJson(value) {
    return JSON.stringify(value).replace(/[\u007f-\uffff]/g, function (c) {
        return '\\u' + ('000' + c.charCodeAt(0).toString(16)).slice(-4);
    });
}
function parse(payload) {
    if (!payload)
        return {};
    try {
        return JSON.parse(payload);
    }
    catch (e) {
        return {};
    }
}
function providerOf(account) {
    if (account.user.appleId)
        return 'Apple';
    if (account.user.googleId)
        return 'Google';
    if (account.customId && account.customId.indexOf('tg_') === 0)
        return 'Telegram';
    return 'guest';
}
/** Still-seated table of the player (rejoin after a restart), else ''. */
function liveActiveMatch(nk, userId, strict) {
    if (strict === void 0) { strict = false; }
    var matchId = activeMatchOf(nk, userId);
    if (!matchId)
        return '';
    try {
        if (nk.matchGet(matchId) === null)
            return '';
        return nk.matchSignal(matchId, 'seated:' + userId) === 'yes' ? matchId : '';
    }
    catch (e) {
        if (strict)
            throw e; // Search must not create another table when the active seat is uncertain.
        return '';
    }
}
var rpcProfile = function (ctx, logger, nk) {
    var userId = ctx.userId;
    settlePendingPrizes(nk, logger, userId); // A prize a table could not pay: before the balance is read.
    settlePendingContracts(nk, logger, userId, loadTuning(ctx, nk, logger).values);
    settlePendingProgress(nk, logger, userId); // Experience a table could not save: before the level is read.
    var envelope = settleSeason(nk, logger, userId);
    var progress = readProgress(nk, userId);
    var level = levelOf(progress.xp, progress.prestige);
    var rewards = grantRewards(nk, logger, userId, level.level);
    var grants = grantCounted(nk, logger, userId, level.level); // Before the balance is read too.
    var account = nk.accountGetId(userId);
    var profile = readProfile(nk, userId);
    recordVisit(nk, logger, userId);
    var catalog = tableCatalog(CONFIG.publicSizes);
    var items = rewards && rewards.items;
    var king = ownsSeasonTitle(nk, userId);
    var expired = profile.title === KING_TITLE && !king;
    return ok({
        user_id: userId,
        name: account.user.displayName || account.user.username,
        balance: Number((account.wallet || {})[WALLET_KEY] || 0),
        avatar: profile.avatar,
        visited: profile.visited,
        lesson_done: profile.lessonDone,
        named: profile.named,
        completed_games: profile.completedGames,
        unseen_games: unseenGames(readGames(nk, userId)),
        respect: profile.respect,
        prestige: progress.prestige,
        pass: passView(passFor(nk, userId), Date.now()),
        cups: progress.cups || {},
        season_prestige: progress.seasonPrestige,
        level: level.level, club_bonus: clubPercent(level.level),
        level_xp: level.xp,
        level_xp_need: level.xpNeed,
        level_prestige_need: level.prestigeNeed,
        level_rewards: LEVEL_REWARDS,
        level_items: items,
        level_grants: grants && grants.paid.length ? grants.paid : undefined, // Counted prizes, already paid.
        // Items no client has shown yet: `kind:id`, confirmed by bc_rewards_seen. No field = not known now.
        new_rewards: rewards ? rewards.unseen.concat(grants ? grants.unseen : []) : undefined,
        season_envelope: envelope, season_king: king,
        title: expired ? (rewards ? rewards.defaultTitle : '') : shownTitle(profile, rewards),
        title_auto: expired || profile.title === undefined,
        provider: providerOf(account),
        active_match: liveActiveMatch(nk, userId),
        dev: devAllowed(ctx.env) || undefined, // The dev window may be offered (dev.ts).
        fees: PAID_FEES,
        tournament_rewards: tournamentRewards(),
        free_tables: catalog.free_tables,
        paid_tables: catalog.paid_tables,
    });
};
/** What a game without a result offers now: "seated" (go back and play), "watch", "playing" (left
 *  early: still running, nothing to open) or "aborted" (its table is gone: the server restarted). */
function runningState(nk, game, userId) {
    try {
        if (nk.matchGet(game.match) === null)
            return 'aborted';
        var answer = nk.matchSignal(game.match, 'game:' + game.id + ':' + userId);
        return answer === 'seated' || answer === 'watch' || answer === 'playing' ? answer : 'aborted';
    }
    catch (e) {
        return 'aborted';
    }
}
/** «Игры»: the player's last games with their results; `state` = done | watch | seated | playing | aborted. */
var rpcGames = function (ctx, logger, nk) {
    var userId = ctx.userId;
    settlePendingPrizes(nk, logger, userId);
    settlePendingContracts(nk, logger, userId, loadTuning(ctx, nk, logger).values);
    settlePendingProgress(nk, logger, userId);
    var games = withProgress(nk, logger, userId, withContracts(nk, logger, userId, readGames(nk, userId))).map(function (g) {
        var row = {};
        for (var key in g)
            if (key !== 'contacts')
                row[key] = g[key];
        row.state = g.ended > 0 ? 'done' : runningState(nk, g, userId);
        return row;
    });
    return ok({ games: games });
};
/** The result screen of a finished game opened (`id` of its record). Payload {id} → {unseen}. */
var rpcGameSeen = function (ctx, logger, nk, payload) {
    var userId = ctx.userId;
    var id = String(parse(payload).id || '');
    var unseen = markGameSeen(nk, userId, id);
    if (unseen < 0) {
        logger.warn('rpc game_seen_failed user=%s game=%s', userId, id);
        return fail('busy');
    }
    return ok({ unseen: unseen });
};
/** «Контракты дня» of today as the client shows them. `now` and `ends` are server time, unix ms. */
function contractsAnswer(nk, userId, today, now, more) {
    var answer = {
        day: today.day, rev: today.rev, now: now, ends: contractDayStart(today.day) + DAY_MS, goals: today.goals,
        chest: { coins: today.chest.coins, state: today.chest.claimed ? 'claimed' : contractsDone(today) ? 'ready' : 'closed' },
        balance: chipsOf(nk, userId),
    };
    for (var k in more)
        answer[k] = more[k];
    return ok(answer);
}
/** Today's goals of the caller. The first call of a day makes them and pays a chest left ready the day before
 *  (`late` = its chips). {error: 'off' | 'busy'}. */
var rpcContracts = function (ctx, logger, nk) {
    var userId = ctx.userId;
    var cfg = loadTuning(ctx, nk, logger).values;
    if (!cfg.contracts)
        return fail('off');
    settlePendingContracts(nk, logger, userId, cfg);
    var now = Date.now();
    var opened = openContracts(nk, logger, userId, now, contractPrices(cfg));
    if (!opened)
        return fail('busy');
    return contractsAnswer(nk, userId, opened.today, now, { late: opened.late });
};
/** The chest. Payload {day}: only the day the player saw, so a late press never opens another one's.
 *  {coins} = given now, 0 when it was open already. {error: 'off' | 'busy' | 'old_day' | 'not_ready'}. */
var rpcContractsClaim = function (ctx, logger, nk, payload) {
    var userId = ctx.userId;
    var cfg = loadTuning(ctx, nk, logger).values;
    if (!cfg.contracts)
        return fail('off');
    var now = Date.now();
    var opened = openContracts(nk, logger, userId, now, contractPrices(cfg));
    if (!opened)
        return fail('busy');
    if (String(parse(payload).day || '') !== opened.today.day)
        return fail('old_day');
    if (!contractsDone(opened.today))
        return fail('not_ready');
    var claim = claimChest(nk, logger, userId, opened.today.day);
    if (!claim)
        return fail('busy');
    return contractsAnswer(nk, userId, claim.day, now, { coins: claim.coins });
};
function clubGiftAnswer(nk, logger, userId, view, more) {
    var answer = {};
    for (var k in view)
        answer[k] = view[k];
    for (var m in more)
        answer[m] = more[m];
    try {
        answer.balance = chipsOf(nk, userId);
    }
    catch (e) {
        answer.balance = null; // Unknown, not zero: the client reads the profile.
        logger.warn('club_gift balance_failed user=%s error=%s', userId, String(e));
    }
    return ok(answer);
}
function playerGiftSchedule(nk, userId) {
    try {
        var bonus = playerClubPercent(nk, userId);
        if (!bonus)
            return CLUB_GIFT_SCHEDULE;
        var values = clubPrices(CLUB_GIFT_SCHEDULE.rewards.map(function (r) { return r.amount; }), bonus);
        return { id: CLUB_GIFT_SCHEDULE.id + '-club' + bonus, bonus: bonus,
            rewards: values.map(function (amount) { return { kind: 'chips', amount: amount }; }) };
    }
    catch (e) {
        return null; // A failed progress read must never sell the player a lower tier.
    }
}
/** Today's «Подарок клуба» of the caller; gives nothing. {error: 'off' | 'busy'}. */
var rpcClubGift = function (ctx, logger, nk) {
    var userId = ctx.userId;
    if (!loadTuning(ctx, nk, logger).values.clubGift)
        return fail('off');
    var got = readGift(nk, logger, userId);
    if (!got)
        return fail('busy');
    var schedule = playerGiftSchedule(nk, userId);
    if (!schedule)
        return fail('busy');
    var view = giftView(got.state, Date.now(), schedule);
    if (!view) {
        logger.error('club_gift future_day user=%s stored=%s', userId, got.state.lastDay);
        return fail('busy');
    }
    return clubGiftAnswer(nk, logger, userId, view, {});
};
/** Today's envelope. Payload {day, scheduleId, expectedTotal} as shown by bc_club_gift; amount and slot come
 *  from the server only. {credited} = chips added by this call (0 on a repeat). {error: 'off' | 'bad_request' |
 *  'busy' | 'old_day' | 'stale'}. */
var rpcClubGiftClaim = function (ctx, logger, nk, payload) {
    var userId = ctx.userId;
    if (!loadTuning(ctx, nk, logger).values.clubGift)
        return fail('off');
    var claim = giftClaimOf(parse(payload));
    if (!claim)
        return fail('bad_request');
    var schedule = playerGiftSchedule(nk, userId);
    if (!schedule)
        return fail('busy');
    var result = claimGift(nk, logger, userId, claim, schedule);
    if (result.error || !result.view)
        return fail(result.error || 'busy');
    return clubGiftAnswer(nk, logger, userId, result.view, { credited: result.credited });
};
var rpcMarkVisited = function (ctx, logger, nk) {
    updateProfile(nk, ctx.userId, function (p) { p.visited = true; });
    return ok({ ok: true });
};
/** The player's own name: shown at tables, in friends lists and on the leaderboard. */
var rpcSetName = function (ctx, logger, nk, payload) {
    var userId = ctx.userId;
    var check = checkName(parse(payload).name, CONFIG.nameMinLen, CONFIG.nameMaxLen);
    if (check.error) {
        logger.info('rpc set_name refused user=%s error=%s', userId, check.error);
        return fail(check.error);
    }
    nk.accountUpdateId(userId, null, check.name, null, null, null, null, null);
    writeChipsRecord(nk, userId, chipsOf(nk, userId));
    updateProfile(nk, userId, function (p) { p.named = true; });
    // Free user text stays out of the logs (logging rule): only its length.
    logger.info('rpc set_name user=%s length=%d', userId, check.name.length);
    return ok({ name: check.name });
};
/** The picture of the player's character. Payload {id}: a number of the portrait atlas. {error: 'bad_avatar' | 'busy'}.
 *  A table keeps the picture its player sat down with. */
var rpcSetAvatar = function (ctx, logger, nk, payload) {
    var userId = ctx.userId;
    var id = parse(payload).id;
    if (id === 1001) {
        if (passFor(nk, userId).owned.indexOf('avatar:magician') < 0)
            return fail('locked');
    }
    else if (typeof id !== 'number' || Math.floor(id) !== id || id < 0 || id >= AVATAR_CHOICE)
        return fail('bad_avatar');
    if (!updateProfile(nk, userId, function (p) { p.avatar = id; })) {
        logger.warn('rpc set_avatar_failed user=%s', userId);
        return fail('busy');
    }
    logger.info('rpc set_avatar user=%s avatar=%d', userId, id);
    return ok({ avatar: id });
};
/** The title shown to the others. Payload {id}: an owned title, '' = none. {error: 'bad_title' | 'locked' | 'busy'}. */
var rpcSetTitle = function (ctx, logger, nk, payload) {
    var userId = ctx.userId;
    var id = parse(payload).id;
    if (typeof id !== 'string')
        return fail('bad_title');
    if (id === KING_TITLE) {
        if (!ownsSeasonTitle(nk, userId))
            return fail('locked');
    }
    else if (id !== '') {
        var progress = readProgress(nk, userId);
        var items = levelRewards(nk, logger, userId, levelOf(progress.xp, progress.prestige).level);
        if (!items)
            return fail('busy');
        if (!items.some(function (item) { return item.kind === 'title' && item.id === id; })) {
            logger.info('rpc set_title refused user=%s', userId);
            return fail('locked');
        }
    }
    if (!updateProfile(nk, userId, function (p) { p.title = id; })) {
        logger.warn('rpc set_title_failed user=%s', userId);
        return fail('busy');
    }
    logger.info('rpc set_title user=%s title=%s', userId, id);
    return ok({ title: id });
};
/** Rewards that were on the player's screen. Payload {keys: ['kind:id']} → {unseen}: what still waits. {error: 'bad_keys' | 'busy'}. */
var rpcRewardsSeen = function (ctx, logger, nk, payload) {
    var userId = ctx.userId;
    var keys = parse(payload).keys;
    if (!Array.isArray(keys) || keys.length === 0 || keys.length > REWARD_KEYS_MAX || !keys.every(function (k) { return typeof k === 'string'; }))
        return fail('bad_keys');
    var items = markRewardsSeen(nk, logger, userId, keys);
    var grants = markGrantsSeen(nk, logger, userId, keys);
    if (!items || !grants)
        return fail('busy');
    var left = items.concat(grants);
    logger.info('rpc rewards_seen user=%s keys=%d unseen=%d', userId, keys.length, left.length);
    return ok({ unseen: left });
};
var rpcSuggestName = function () {
    return ok({ name: randomName(Math.random) });
};
/** Matchmaking: an open table of this kind without blocked players, else a new one. */
var rpcFindTable = function (ctx, logger, nk, payload) {
    try {
        var active = liveActiveMatch(nk, ctx.userId, true);
        if (active)
            return ok({ match_id: active, active: true });
    }
    catch (e) {
        logger.warn('find_table active check failed: %s', e);
        return fail('already_playing');
    }
    var req = parse(payload);
    var userId = ctx.userId;
    var mode = req.mode === 'series' ? 'series' : 'quick';
    var fee = Number(req.fee || 0);
    if (fee > 0) {
        if (PAID_FEES.indexOf(fee) < 0)
            return fail('bad_fee');
        mode = 'series';
        if (chipsOf(nk, userId) < fee)
            return fail('not_enough_chips');
    }
    var size = publicSizeFor(mode, req.size);
    if (size <= 0)
        return fail('bad_size');
    var blocked = readBlocked(nk, userId);
    var query = '+label.k:public +label.m:' + mode + ' +label.s:' + size + ' +label.f:' + fee + ' +label.o:1';
    var matches = nk.matchList(20, true, null, 0, size, query) || [];
    var tables = [];
    var others = [];
    for (var i = 0; i < matches.length; i++) {
        var label = {};
        try {
            label = JSON.parse(matches[i].label);
        }
        catch (e) {
            continue;
        }
        var users = label.u || [];
        if (users.indexOf(userId) >= 0)
            return ok({ match_id: matches[i].matchId });
        if (users.some(function (u) { return blocked.indexOf(u) >= 0; }))
            continue;
        others = others.concat(users);
        tables.push({ id: matches[i].matchId, users: users, band: label.band || 0 });
    }
    if (others.length) {
        var blocks = nk.storageRead(others.map(function (id) { return { collection: COLLECTION, userId: id, key: 'blocked' }; }));
        blocks.forEach(function (row) { if ((row.value.ids || []).indexOf(userId) >= 0)
            blocked.push(row.userId); });
        tables = tables.filter(function (t) { return !t.users.some(function (id) { return blocked.indexOf(id) >= 0; }); });
    }
    var selected = chooseTable(nk, logger, userId, tables);
    if (selected)
        return ok({ match_id: selected });
    var matchId = nk.matchCreate(MATCH_MODULE, { kind: 'public', mode: mode, size: size, fee: fee });
    logger.info('rpc find_table created match=%s mode=%s size=%d fee=%d user=%s', matchId, mode, size, fee, userId);
    return ok({ match_id: matchId });
};
function createRoomMatch(nk, logger, userId, code, company, size) {
    var matchId = nk.matchCreate(MATCH_MODULE, { kind: 'friends', host: userId, code: code, company: company, size: String(size) });
    setRoomMatch(nk, code, matchId);
    logger.info('rpc room_created match=%s code=%s user=%s', matchId, code, userId);
    return matchId;
}
function freeRoomCode(nk) {
    for (var i = 0; i < 10; i++) {
        var code = newRoomCode();
        var taken = nk.storageRead([{ collection: ROOM_CODES, key: code, userId: SYSTEM_USER }]);
        if (!taken || taken.length === 0)
            return code;
    }
    return newRoomCode();
}
var rpcCreateRoom = function (ctx, logger, nk, payload) {
    var size = Number(parse(payload).size) || CONFIG.roomSizes[0];
    var userId = ctx.userId;
    var code = freeRoomCode(nk);
    var name = displayNameOf(nk, userId);
    return ok({ match_id: createRoomMatch(nk, logger, userId, code, 'Стол · ' + name, size), code: code });
};
/** A code from an invite: the room alive now, or a fresh room for a company's permanent code. */
var rpcJoinRoom = function (ctx, logger, nk, payload) {
    var code = String(parse(payload).code || '').toUpperCase();
    if (!/^[A-Z0-9]{6}$/.test(code))
        return fail('bad_code');
    var objects = nk.storageRead([{ collection: ROOM_CODES, key: code, userId: SYSTEM_USER }]);
    if (!objects || objects.length === 0)
        return fail('room_not_found');
    var value = objects[0].value;
    var matchId = String(value.matchId || '');
    if (matchId && nk.matchGet(matchId) !== null)
        return ok({ match_id: matchId, code: code });
    if (!value.company)
        return fail('room_not_found');
    return openPermanentRoom(nk, ctx.userId, code, String(value.company), String(value.owner), objects[0]);
};
/** The first mission is played on the client; the server only remembers that it was played. */
var rpcLessonDone = function (ctx, logger, nk) {
    updateProfile(nk, ctx.userId, function (p) { p.lessonDone = true; p.visited = true; });
    logger.info('lesson done user=%s', ctx.userId);
    return ok({});
};
function confirmedIds(nk, userId) {
    var ids = [];
    var cursor = '';
    do {
        var page = nk.friendsList(userId, 1000, 0, cursor || undefined);
        (page.friends || []).forEach(function (f) {
            if (f.user && !f.state)
                ids.push(f.user.userId);
        });
        cursor = page.cursor || '';
    } while (cursor);
    return ids;
}
/** Resolve both directions in batches, including members outside the personal friend list. */
function excludedPeers(nk, userId, peers) {
    var blocked = readBlocked(nk, userId);
    for (var i = 0; i < peers.length; i += 100) {
        nk.storageRead(peers.slice(i, i + 100).map(function (id) {
            return { collection: COLLECTION, key: 'blocked', userId: id };
        })).forEach(function (row) {
            if ((row.value.ids || []).indexOf(userId) >= 0)
                blocked.push(row.userId);
        });
    }
    return blocked;
}
/** Read the original owner lists, including companies created before sharing existed.
 * Every view names the OTHER players only. A personal block overrides a shared group. */
function sharedCompanies(nk, userId) {
    var friends = confirmedIds(nk, userId);
    var owners = [userId].concat(friends);
    var result = [];
    for (var offset = 0; offset < owners.length; offset += 100) {
        var rows = nk.storageRead(owners.slice(offset, offset + 100).map(function (id) {
            return { collection: COLLECTION, key: 'companies', userId: id };
        }));
        rows.forEach(function (row) {
            var owner = row.userId;
            var allowed = owner === userId ? friends : null;
            (row.value.companies || []).forEach(function (c) {
                if (c.revision && c.owner) {
                    // Edited groups are stored for each member. Read only the caller's copy.
                    if (owner === userId)
                        result.push(c);
                    return;
                }
                if (owner !== userId && c.members.indexOf(userId) < 0)
                    return;
                if (!allowed)
                    allowed = confirmedIds(nk, owner);
                if (owner !== userId && allowed.indexOf(userId) < 0)
                    return;
                var others = owner === userId ? [] : [owner];
                c.members.forEach(function (id) {
                    if (id !== userId && others.indexOf(id) < 0 && allowed.indexOf(id) >= 0)
                        others.push(id);
                });
                result.push({ id: c.id, name: c.name, code: c.code, members: others, owner: owner });
            });
        });
    }
    var peers = [];
    result.forEach(function (c) {
        c.members.forEach(function (id) { if (peers.indexOf(id) < 0)
            peers.push(id); });
    });
    if (!peers.length)
        return result;
    var blocked = excludedPeers(nk, userId, peers);
    return result.filter(function (c) {
        c.members = c.members.filter(function (id) { return blocked.indexOf(id) < 0; });
        return blocked.indexOf(c.owner) < 0;
    });
}
var rpcSocial = function (ctx, logger, nk) {
    var userId = ctx.userId;
    var friends = (nk.friendsList(userId, 100).friends || []).filter(function (f) { return f.user && f.state !== 3; })
        .map(function (f) {
        var u = f.user;
        return { id: u.userId, name: u.displayName || u.username, online: u.online, state: f.state,
            avatar: readProfile(nk, u.userId).avatar };
    });
    var companies = sharedCompanies(nk, userId);
    var ids = [];
    companies.forEach(function (c) {
        c.members.forEach(function (id) { if (ids.indexOf(id) < 0)
            ids.push(id); });
    });
    var connected = [];
    var names = {};
    for (var i = 0; i < ids.length; i += 100) {
        nk.usersGetId(ids.slice(i, i + 100)).forEach(function (u) {
            names[u.userId] = u.displayName || u.username;
            if (u.online)
                connected.push(u.userId);
        });
    }
    var tables = [];
    if (companies.length) {
        var rooms = nk.storageRead(companies.map(function (c) {
            return { collection: ROOM_CODES, key: c.code, userId: SYSTEM_USER };
        }));
        rooms.forEach(function (room) {
            var id = room.value.matchId;
            var company = companies.filter(function (c) { return c.code === room.key && c.owner === room.value.owner; })[0];
            if (!company || !id || room.value.closed)
                return;
            var match = nk.matchGet(id);
            if (!match || !match.label)
                return;
            var label = parse(match.label);
            if (label.k !== 'friends' || !label.a || label.p === 'finished')
                return;
            var faces = [];
            label.u.forEach(function (uid, index) {
                if (company.members.indexOf(uid) >= 0 && label.a[index] >= 0)
                    faces.push(label.a[index]);
            });
            if (faces.length)
                tables.push({ company_id: company.id, match_id: id, name: company.name,
                    avatars: faces, seats: label.n, size: label.s, join: label.p === 'waiting' && label.n < label.s });
        });
    }
    return ok({ friends: friends, recent: readRecent(nk, userId), companies: companies, tables: tables, company_names: names, company_online: connected });
};
/** Requests to players who have no account (a public table's bot, a deleted one): kept for the sender only
 *  in server-only storage, so such a player answers like any other who has not accepted yet. */
var UNANSWERED = 'unanswered';
var UNANSWERED_KEPT = 200;
function readUnanswered(nk, userId) {
    var obj = readObject(nk, userId, UNANSWERED);
    return obj ? { ids: obj.value.ids || [], version: obj.version } : { ids: [], version: '*' };
}
/** What `target` is to the player: none | sent (my request waits) | incoming (theirs waits) | friend. */
function relationOf(nk, userId, target) {
    var cursor = '';
    do {
        var page = nk.friendsList(userId, 1000, undefined, cursor || undefined);
        var found = (page.friends || []).filter(function (f) { return f.user && f.user.userId === target; })[0];
        if (found)
            return ['friend', 'sent', 'incoming'][Number(found.state || 0)] || 'none';
        cursor = page.cursor || '';
    } while (cursor);
    return readUnanswered(nk, userId).ids.indexOf(target) >= 0 ? 'sent' : 'none';
}
/** A history reference only resolves inside the caller's own finished games. */
function friendTarget(nk, owner, payload) {
    var ref = String(parse(payload).user_id || '');
    if (ref.length > 64)
        return '';
    if (ref.indexOf('game:') !== 0)
        return ref;
    var parts = ref.split(':');
    if (parts.length !== 3 || !parts[1] || !/^[0-9]$/.test(parts[2]))
        return '';
    var games = readGames(nk, owner);
    for (var i = 0; i < games.length; i++) {
        var g = games[i];
        if (g.id === parts[1] && g.ended > 0 && g.contacts)
            return g.contacts[Number(parts[2])] || '';
    }
    return '';
}
/** Payload {user_id} → {state}, see relationOf. */
var rpcRelation = function (ctx, logger, nk, payload) {
    try {
        var target = friendTarget(nk, ctx.userId, payload);
        if (!target || target === ctx.userId)
            return fail('bad_user');
        return ok({ state: relationOf(nk, ctx.userId, target) });
    }
    catch (e) {
        logger.warn('rpc relation_failed user=%s error=%s', ctx.userId, String(e));
        return fail('busy');
    }
};
/** Friend request, or the consent to theirs. Payload {user_id} → {ok, state}: the relation read after it,
 *  never a guess. Nothing is sent again to a friend or while a request waits. {error: 'bad_user' | 'busy'}. */
var rpcAddFriend = function (ctx, logger, nk, payload) {
    var userId = ctx.userId;
    try {
        var target = friendTarget(nk, userId, payload);
        if (!target || target === userId)
            return fail('bad_user');
        var state = relationOf(nk, userId, target);
        if (state === 'friend' || state === 'sent')
            return ok({ ok: true, state: state });
        if (nk.usersGetId([target]).length > 0) {
            try {
                nk.friendsAdd(userId, ctx.username, [target], [], {});
            }
            catch (e) {
                logger.warn('rpc add_friend_failed user=%s error=%s', userId, String(e)); // The relation below tells.
            }
        }
        else {
            var kept = readUnanswered(nk, userId);
            nk.storageWrite([{ collection: COLLECTION, key: UNANSWERED, userId: userId, version: kept.version,
                    value: { ids: kept.ids.concat([target]).slice(-UNANSWERED_KEPT) }, permissionRead: 0, permissionWrite: 0 }]);
        }
        state = relationOf(nk, userId, target);
        logger.info('rpc add_friend user=%s state=%s', userId, state);
        return state === 'friend' || state === 'sent' ? ok({ ok: true, state: state }) : fail('busy');
    }
    catch (e) {
        logger.warn('rpc add_friend_failed user=%s error=%s', userId, String(e));
        return fail('busy');
    }
};
var COMPANY_LIMIT = 6;
function companyRoomSize(count) {
    return count <= CONFIG.roomSizes[0] ? CONFIG.roomSizes[0] : COMPANY_LIMIT;
}
var rpcCreateCompany = function (ctx, logger, nk, payload) {
    var req = parse(payload);
    var userId = ctx.userId;
    var name = String(req.name || '').trim().slice(0, 24);
    if (!name)
        return fail('bad_name');
    var members = Array.isArray(req.members) ? req.members.map(String) : [];
    var allowed = confirmedIds(nk, userId);
    if (members.length + 1 > COMPANY_LIMIT)
        return fail('full');
    if (members.some(function (id, i) {
        return id === userId || members.indexOf(id) !== i || allowed.indexOf(id) < 0;
    }))
        return fail('bad_members');
    var excluded = excludedPeers(nk, userId, members);
    if (members.some(function (id) { return excluded.indexOf(id) >= 0; }))
        return fail('bad_members');
    var saved = readObject(nk, userId, 'companies');
    var list = saved ? saved.value.companies : [];
    var code = freeRoomCode(nk);
    var company = { id: nk.uuidv4(), name: name, code: code, members: members };
    list.push(company);
    try {
        nk.storageWrite([{
                collection: COLLECTION, key: 'companies', userId: userId, value: { companies: list },
                version: saved ? saved.version : '*', permissionRead: 0, permissionWrite: 0,
            }, {
                collection: ROOM_CODES, key: code, userId: SYSTEM_USER, version: '*',
                value: { matchId: '', company: name, owner: userId, size: companyRoomSize(members.length + 1) }, permissionRead: 0, permissionWrite: 0,
            }]);
    }
    catch (e) {
        return fail('busy');
    }
    members.forEach(function (id) {
        try {
            nk.notificationSend(id, 'company', {}, NOTIFY_COMPANY, userId, false);
        }
        catch (e) {
            logger.warn('company notify failed %s', e);
        }
    });
    logger.info('rpc company_created user=%s code=%s members=%d', userId, code, members.length);
    return ok({ company: company });
};
/** One version-checked write updates the code and all per-player views together.
 * An old group has only the creator's list. Freeze its current roster on first edit. */
var rpcEditCompany = function (ctx, logger, nk, payload) {
    var req = parse(payload);
    var actor = ctx.userId;
    var view = sharedCompanies(nk, actor).filter(function (c) { return c.id === req.company_id; })[0];
    if (!view || !view.owner)
        return fail('company_not_found');
    var owner = view.owner;
    var source = readObject(nk, owner, 'companies');
    if (!source)
        return fail('company_not_found');
    var current = source.value.companies.filter(function (c) { return c.id === view.id; })[0];
    if (!current || (current.owner && current.owner !== owner) || (current.revision || 0) !== req.revision)
        return fail('stale');
    var name = current.name;
    var nextOwner = owner;
    var roster = [owner];
    var valid = current.revision ? current.members : confirmedIds(nk, owner);
    current.members.forEach(function (id) {
        if (valid.indexOf(id) >= 0 && roster.indexOf(id) < 0)
            roster.push(id);
    });
    if (roster.indexOf(actor) < 0)
        return fail('company_not_found');
    var affected = roster.slice();
    var target = String(req.target || '');
    if (actor !== owner && req.action !== 'leave')
        return fail('not_owner');
    switch (req.action) {
        case 'rename':
            name = String(req.name || '').trim();
            if (!name || name.length > 24 || /[\r\n]/.test(name))
                return fail('bad_name');
            break;
        case 'add':
            if (roster.length >= COMPANY_LIMIT)
                return fail('full');
            if (!target || roster.indexOf(target) >= 0 || confirmedIds(nk, actor).indexOf(target) < 0 ||
                excludedPeers(nk, actor, [target]).indexOf(target) >= 0)
                return fail('bad_members');
            roster.push(target);
            affected.push(target);
            break;
        case 'transfer':
            if (target === actor || roster.indexOf(target) < 0 || view.members.indexOf(target) < 0)
                return fail('bad_members');
            nextOwner = target;
            break;
        case 'leave':
            if (actor === owner)
                return fail('transfer_first');
            roster.splice(roster.indexOf(actor), 1);
            break;
        case 'close':
            if (roster.length !== 1)
                return fail('transfer_first');
            roster = [];
            break;
        default: return fail('bad_action');
    }
    var room = nk.storageRead([{ collection: ROOM_CODES, key: current.code, userId: SYSTEM_USER }])[0];
    if (room && room.value.owner && room.value.owner !== owner)
        return fail('stale');
    var writes = [{
            collection: ROOM_CODES, key: current.code, userId: SYSTEM_USER, permissionRead: 0, permissionWrite: 0,
            version: room ? room.version : '*',
            value: roster.length ? { matchId: room ? room.value.matchId : '', owner: nextOwner, company: name, size: companyRoomSize(roster.length) } : { closed: true },
        }];
    var revision = (current.revision || 0) + 1;
    affected.forEach(function (id) {
        var old = id === owner ? source : readObject(nk, id, 'companies');
        var list = old ? old.value.companies.filter(function (c) { return c.id !== current.id; }) : [];
        if (roster.indexOf(id) >= 0)
            list.push({
                id: current.id, code: current.code, name: name, owner: nextOwner, revision: revision,
                members: roster.filter(function (member) { return member !== id; }),
            });
        writes.push({ collection: COLLECTION, key: 'companies', userId: id, version: old ? old.version : '*',
            value: { companies: list }, permissionRead: 0, permissionWrite: 0 });
    });
    try {
        nk.storageWrite(writes);
    }
    catch (e) {
        return fail('stale');
    }
    if ((req.action === 'rename' || req.action === 'add') && room && room.value.matchId) {
        try {
            nk.matchSignal(room.value.matchId, 'refresh_company');
        }
        catch (e) {
            logger.debug('company room no longer live');
        }
    }
    affected.forEach(function (id) {
        if (id === actor)
            return;
        try {
            nk.notificationSend(id, 'company', {}, NOTIFY_COMPANY, actor, false);
        }
        catch (e) {
            logger.warn('company notify failed %s', e);
        }
    });
    return ok({ ok: true, revision: revision });
};
/** Company room by its permanent code: join the live one or open it. */
var rpcOpenCompany = function (ctx, logger, nk, payload) {
    var userId = ctx.userId;
    var id = String(parse(payload).company_id || '');
    var company = sharedCompanies(nk, userId).filter(function (c) { return c.id === id; })[0];
    if (!company)
        return fail('company_not_found');
    var row = nk.storageRead([{ collection: ROOM_CODES, key: company.code, userId: SYSTEM_USER }])[0];
    return openPermanentRoom(nk, userId, company.code, company.name, company.owner, row);
};
/** A concurrent opener uses the winning room. An unclaimed empty match expires on its own. */
function openPermanentRoom(nk, userId, code, name, owner, row) {
    if (row && (row.value.closed || (row.value.owner && row.value.owner !== owner)))
        return fail('company_not_found');
    if (row && row.value.company)
        name = row.value.company;
    var live = row && row.value.matchId;
    if (live && nk.matchGet(live))
        return ok({ match_id: live, code: code });
    var size = row && row.value.size;
    if (!size) {
        var saved = readObject(nk, owner, 'companies');
        var groups = saved ? saved.value.companies : [];
        var group = groups.filter(function (c) { return c.code === code; })[0];
        size = companyRoomSize(group ? group.members.length + 1 : 1);
    }
    var matchId = nk.matchCreate(MATCH_MODULE, { kind: 'friends', host: userId, code: code, company: name, size: String(size) });
    try {
        nk.storageWrite([{
                collection: ROOM_CODES, key: code, userId: SYSTEM_USER, version: row ? row.version : '*',
                value: { matchId: matchId, company: name, owner: owner, size: size }, permissionRead: 0, permissionWrite: 0,
            }]);
    }
    catch (e) {
        matchId = roomMatchOf(nk, code);
        if (!matchId)
            return fail('busy');
    }
    return ok({ match_id: matchId, code: code });
}
/** In-app invites (socket notifications); push services come with the platform builds. */
var rpcInvite = function (ctx, logger, nk, payload) {
    var req = parse(payload);
    var userId = ctx.userId;
    var code = String(req.code || '').toUpperCase();
    if (!roomMatchOf(nk, code))
        return fail('room_not_found');
    var ids = Array.isArray(req.user_ids) ? req.user_ids.map(String) : [];
    if (req.company_id) {
        var company = sharedCompanies(nk, userId).filter(function (c) { return c.id === String(req.company_id); })[0];
        if (company)
            ids = ids.concat(company.members);
    }
    var name = displayNameOf(nk, userId);
    var sent = 0;
    for (var i = 0; i < ids.length && i < 20; i++) {
        if (ids[i] === userId || ids.indexOf(ids[i]) !== i)
            continue;
        try {
            if (readBlocked(nk, ids[i]).indexOf(userId) >= 0 || readBlocked(nk, userId).indexOf(ids[i]) >= 0)
                continue;
            nk.notificationSend(ids[i], name + ' зовёт за стол', { code: code, from: name }, NOTIFY_ROOM_INVITE, userId, true);
            sent++;
        }
        catch (e) {
            logger.debug('rpc invite skipped target=%s', ids[i]);
        }
    }
    logger.info('rpc invite user=%s code=%s sent=%d', userId, code, sent);
    return ok({ sent: sent });
};
/** Payload {user_id, reason, block?, name?, avatar?}: a complaint for the moderator with the name of that
 *  moment and the game it was made in; `block` also puts the player on the caller's block list. */
var rpcReport = function (ctx, logger, nk, payload) {
    var req = parse(payload);
    var userId = ctx.userId;
    var target = String(req.user_id || '');
    if (!target || target === userId)
        return fail('bad_user');
    var seen = seenPlayer(req);
    try {
        if (req.block === true)
            changeBlocked(nk, userId, target, seen);
        var user = nk.usersGetId([target])[0];
        nk.storageWrite([{
                collection: 'reports', key: nk.uuidv4(), userId: SYSTEM_USER,
                value: { from: userId, target: target, name: user ? user.displayName || user.username : seen.name,
                    reason: String(req.reason || '').slice(0, 40), match: activeMatchOf(nk, userId), time: Date.now() },
                permissionRead: 0, permissionWrite: 0,
            }]);
    }
    catch (e) {
        logger.warn('rpc report_failed user=%s error=%s', userId, String(e));
        return fail('busy');
    }
    logger.info('rpc report from=%s target=%s block=%s', userId, target, String(req.block === true));
    return ok({ ok: true });
};
/** Payload {user_id}. The game now asks for it inside bc_report; builds already installed call this. */
var rpcBlock = function (ctx, logger, nk, payload) {
    var userId = ctx.userId;
    var req = parse(payload);
    var target = String(req.user_id || '');
    if (!target || target === userId)
        return fail('bad_user');
    changeBlocked(nk, userId, target, seenPlayer(req));
    return ok({ ok: true });
};
var rpcUnblock = function (ctx, logger, nk, payload) {
    var userId = ctx.userId;
    var target = String(parse(payload).user_id || '');
    if (!target)
        return fail('bad_user');
    changeBlocked(nk, userId, target, null);
    logger.info('rpc unblock user=%s target=%s', userId, target);
    return ok({ ok: true });
};
/** The caller's block list: {players: [{id, name, avatar}]}. */
var rpcBlocked = function (ctx, logger, nk) {
    return ok({ players: blockedPlayers(nk, ctx.userId) });
};
/** Store requirement: delete the account from inside the app. */
var rpcDeleteAccount = function (ctx, logger, nk) {
    var userId = ctx.userId;
    logger.info('rpc delete_account user=%s', userId);
    deleteLeaderRecords(nk, logger, userId);
    nk.accountDeleteId(userId, false);
    return ok({ ok: true });
};
/** Platform sign-in (Google / Apple / Telegram) needs the platform SDKs of the store builds. */
var rpcLink = function () {
    return fail('provider_unavailable');
};
/** New player: random «Хитрый Лис» name (the client asks to confirm or change it), starting chips, leaderboard row. */
var afterAuthenticateDevice = function (ctx, logger, nk, session) {
    if (!session || !session.created)
        return;
    var userId = ctx.userId;
    var name = randomName(Math.random);
    nk.accountUpdateId(userId, null, name, null, null, null, null, null);
    changeChips(nk, logger, userId, loadTuning(ctx, nk, logger).values.startingChips, 'starting_chips', {});
    logger.info('account created user=%s name=%s', userId, name);
};
/** Live settings (tuning.ts), for admin tools only: server to server with the http_key, no user
 *  (a player's session gets `forbidden`). Payload {} → report; {set: {key: number | null}} →
 *  change (null = back to the default); {reset: true} → every setting back to its default.
 *  New tables get the new values; running tables keep theirs. */
var rpcAdminTuning = function (ctx, logger, nk, payload) {
    if (ctx.userId) {
        logger.warn('rpc admin_tuning refused user=%s', ctx.userId);
        return asciiJson({ error: 'forbidden' });
    }
    var req = parse(payload);
    var problems = [];
    var base = tuningBase(ctx.env, problems);
    var clean = cleanTuning(base, readTuningStored(nk));
    var next = clean.overrides;
    if (req.reset === true) {
        next = {};
    }
    else if (req.set !== undefined) {
        var patched = patchTuning(base, clean.overrides, req.set);
        if (patched.error) {
            logger.warn('rpc admin_tuning rejected key=%s error=%s', patched.key, patched.error);
            return asciiJson({ error: patched.error, key: patched.key });
        }
        next = patched.overrides;
    }
    if (req.reset === true || req.set !== undefined) {
        writeTuningStored(nk, next);
        var changes = tuningChanges(base, clean.overrides, next);
        for (var i = 0; i < changes.length; i++)
            logger.info('tuning set key=%s from=%s to=%s', changes[i][0], String(changes[i][1]), String(changes[i][2]));
        logger.info('rpc admin_tuning saved changes=%d overrides=%s', changes.length, JSON.stringify(next));
    }
    return asciiJson({ settings: tuningReport(base, next), ignored: problems.concat(clean.dropped) });
};
// Dev tools of a test server: chips, level, experience, prestige, contracts and rewards on demand, for the
// caller's own account only. They work only when the server runs with BC_DEV=1 (server/.env): without it
// bc_dev answers `forbidden` and bc_profile says nothing about it. The client's build decides nothing.
/** Largest amount of one press. */
var DEV_MAX = 10000000;
function devAllowed(env) {
    return String((env || {})['BC_DEV'] || '') === '1';
}
/** Experience at which this level begins. */
function xpAtLevel(level) {
    var xp = 0;
    for (var l = 1; l < level; l++)
        xp += xpToNext(l);
    return xp;
}
/** Changes the caller's totals and the prestige boards. False = not saved. */
function devProgress(nk, userId, change) {
    for (var attempt = 0; attempt < PROGRESS.writeAttempts; attempt++) {
        var obj = readObject(nk, userId, PROGRESS_KEY);
        var season = seasonAt(Date.now()).number;
        var p = progressFrom(obj ? obj.value : null, season);
        var before = p.prestige;
        change(p);
        try {
            writeObject(nk, userId, PROGRESS_KEY, p, obj ? obj.version : '*');
        }
        catch (e) {
            continue; // A game ended meanwhile: take its totals and try again.
        }
        if (p.prestige !== before) {
            // The boards keep the best score: a lower one needs the old record gone.
            if (p.prestige < before) {
                nk.leaderboardRecordDelete(LEADERBOARD_PRESTIGE, userId);
                createBoard(nk, seasonBoardId(season));
                nk.leaderboardRecordDelete(seasonBoardId(season), userId);
            }
            if (p.prestige > 0)
                writePrestigeRecords(nk, { id: userId, name: displayNameOf(nk, userId), avatar: readProfile(nk, userId).avatar }, p, season);
        }
        return true;
    }
    return false;
}
/** The start of a level; the last ones also get the prestige they ask for. */
function toLevel(p, level) {
    var to = Math.max(1, Math.min(PROGRESS.maxLevel, level));
    p.xp = xpAtLevel(to);
    p.prestige = Math.max(p.prestige, prestigeForLevel(to));
}
/** `contracts_done` = every goal reached (paid as in a game, the chest is ready), `contracts_reset` = the same goals from
 *  zero and the chest closed, `contracts_new` = other goals from zero. */
function devContracts(nk, logger, userId, cfg, op) {
    if (!cfg.contracts)
        return false;
    var prices = contractPrices(cfg);
    for (var attempt = 0; attempt < 5; attempt++) {
        var opened = openContracts(nk, logger, userId, Date.now(), prices);
        if (!opened)
            return false;
        var key = opened.today.day;
        var got = readContracts(nk, userId, [key])[key];
        if (!got)
            continue;
        var day = got.value;
        var rev = day.rev;
        var coins = 0;
        if (op === 'contracts_done') {
            day.goals.forEach(function (g) {
                if (!goalDone(g))
                    coins += g.coins;
                g.have = g.need;
            });
        }
        else if (op === 'contracts_reset') {
            day.goals.forEach(function (g) { g.have = 0; });
            day.chest.claimed = false;
        }
        else {
            var last = day.goals.map(function (g) { return g.id; });
            day = newContractDay(key, pickContracts(CONFIG.contracts, CONFIG.contractsFirstDay, userId, key + '/' + rev, last), contractPrices(cfg, playerClubPercent(nk, userId)));
        }
        day.rev = rev + 1;
        try {
            commitContracts(nk, logger, userId, [contractWrite(userId, CONTRACTS, key, day, got.version)], coins, { reason: 'dev' });
            return true;
        }
        catch (e) {
            // Changed meanwhile: read again.
        }
    }
    return false;
}
/** Everything the level gave is granted anew and announced as new; the choice of a title is forgotten. */
function devRewards(nk, logger, userId) {
    if (!updateProfile(nk, userId, function (p) { delete p.title; }))
        return false;
    writeObject(nk, userId, LEVEL_ITEMS_KEY, { items: [], unseen: [] });
    var p = readProgress(nk, userId);
    return grantRewards(nk, logger, userId, levelOf(p.xp, p.prestige).level) !== null;
}
/** One command of the dev window. Payload {op, value} → {ok} | {error: 'forbidden' | 'bad_op' | 'bad_value' | 'busy'}. */
var rpcDev = function (ctx, logger, nk, payload) {
    var userId = ctx.userId;
    if (!userId || !devAllowed(ctx.env))
        return fail('forbidden');
    var req = parse(payload);
    var op = String(req.op || '');
    var value = req.value === undefined ? 0 : req.value;
    if (typeof value !== 'number' || value % 1 !== 0 || Math.abs(value) > DEV_MAX)
        return fail('bad_value');
    var done = false;
    if (op === 'season_test') {
        var key = 'dev_season_test_v1';
        if (readObject(nk, userId, key))
            return fail('already_paid');
        var tier = PROGRESS.prizeTiers[PROGRESS.prizeTiers.length - 1];
        try {
            commitSeason(nk, logger, userId, key, { season: 0, chips: tier.chips, top: tier.top }, true);
            done = true;
        }
        catch (e) {
            if (readObject(nk, userId, key))
                return fail('already_paid');
            return fail('busy');
        }
    }
    else if (op === 'chips') {
        try {
            changeChips(nk, logger, userId, Math.max(value, -chipsOf(nk, userId)), 'dev', {});
            done = true;
        }
        catch (e) {
            logger.warn('dev chips_failed user=%s error=%s', userId, String(e));
        }
    }
    else if (op === 'xp') {
        done = devProgress(nk, userId, function (p) { p.xp = Math.max(0, p.xp + value); });
    }
    else if (op === 'level') {
        done = devProgress(nk, userId, function (p) { toLevel(p, value); });
    }
    else if (op === 'level_add') {
        done = devProgress(nk, userId, function (p) { toLevel(p, levelOf(p.xp, p.prestige).level + value); });
    }
    else if (op === 'level_edge') {
        // One point short of the next level: any finished game raises it.
        done = devProgress(nk, userId, function (p) {
            var level = levelOf(p.xp, p.prestige).level;
            if (level >= PROGRESS.maxLevel)
                return;
            toLevel(p, level + 1);
            p.xp -= 1;
        });
    }
    else if (op === 'prestige') {
        done = devProgress(nk, userId, function (p) {
            p.prestige = Math.max(0, p.prestige + value);
            p.seasonPrestige = Math.max(0, p.seasonPrestige + value);
        });
    }
    else if (op === 'contracts_done' || op === 'contracts_reset' || op === 'contracts_new') {
        done = devContracts(nk, logger, userId, loadTuning(ctx, nk, logger).values, op);
    }
    else if (op === 'rewards') {
        done = devRewards(nk, logger, userId);
    }
    else if (op === 'games_add') {
        // The first games with hints (completedGames): counted as if they were played. The last one ends
        // the whole onboarding: without the lesson the menu shows no «Контракты дня».
        done = updateProfile(nk, userId, function (p) {
            p.completedGames = Math.max(0, Math.min(CONFIG.completedGamesCap, p.completedGames + value));
            if (p.completedGames >= CONFIG.completedGamesCap)
                p.lessonDone = p.visited = true;
        });
    }
    else if (op === 'newcomer') {
        done = updateProfile(nk, userId, function (p) {
            p.visited = false;
            p.lessonDone = false;
            p.named = false;
            p.completedGames = 0;
        });
    }
    else {
        return fail('bad_op');
    }
    logger.info('dev command user=%s op=%s value=%d done=%s', userId, op, value, String(done));
    return done ? ok({ ok: true }) : fail('busy');
};
// Nakama entry point: registers the table match, the lobby RPCs and the account hook.
// Built by `npm run build` into ../nakama/modules/index.js (one ES5 file, global functions).
/** Before-hook of every Nakama request the game never makes. It throws: a returned null would let the requests
 *  without a body (the account itself, its deletion) through. */
var refuseDirect = function (ctx, logger) {
    logger.warn('direct request refused user=%s', ctx.userId || '');
    throw { message: 'forbidden', code: 7 /* nkruntime.Codes.PERMISSION_DENIED */ };
};
var InitModule = function (ctx, logger, nk, initializer) {
    ensureBoards(nk);
    initializer.registerMatch(MATCH_MODULE, {
        matchInit: matchInit,
        matchJoinAttempt: matchJoinAttempt,
        matchJoin: matchJoin,
        matchLeave: matchLeave,
        matchLoop: matchLoop,
        matchTerminate: matchTerminate,
        matchSignal: matchSignal,
    });
    initializer.registerRpc('bc_profile', rpcProfile);
    initializer.registerRpc('bc_games', rpcGames);
    initializer.registerRpc('bc_game_seen', rpcGameSeen);
    initializer.registerRpc('bc_contracts', rpcContracts);
    initializer.registerRpc('bc_contracts_claim', rpcContractsClaim);
    initializer.registerRpc('bc_club_gift', rpcClubGift);
    initializer.registerRpc('bc_club_gift_claim', rpcClubGiftClaim);
    initializer.registerRpc('bc_mark_visited', rpcMarkVisited);
    initializer.registerRpc('bc_set_name', rpcSetName);
    initializer.registerRpc('bc_equip', rpcEquip);
    initializer.registerRpc('bc_set_title', rpcSetTitle);
    initializer.registerRpc('bc_set_avatar', rpcSetAvatar);
    initializer.registerRpc('bc_rewards_seen', rpcRewardsSeen);
    initializer.registerRpc('bc_suggest_name', rpcSuggestName);
    initializer.registerRpc('bc_find_table', rpcFindTable);
    initializer.registerRpc('bc_create_room', rpcCreateRoom);
    initializer.registerRpc('bc_join_room', rpcJoinRoom);
    initializer.registerRpc('bc_lesson_done', rpcLessonDone);
    initializer.registerRpc('bc_leaders', rpcLeaders);
    initializer.registerRpc('bc_season_seen', rpcSeasonSeen);
    initializer.registerRpc('bc_social', rpcSocial);
    initializer.registerRpc('bc_relation', rpcRelation);
    initializer.registerRpc('bc_add_friend', rpcAddFriend);
    initializer.registerRpc('bc_create_company', rpcCreateCompany);
    initializer.registerRpc('bc_edit_company', rpcEditCompany);
    initializer.registerRpc('bc_open_company', rpcOpenCompany);
    initializer.registerRpc('bc_invite', rpcInvite);
    initializer.registerRpc('bc_report', rpcReport);
    initializer.registerRpc('bc_block', rpcBlock);
    initializer.registerRpc('bc_unblock', rpcUnblock);
    initializer.registerRpc('bc_blocked', rpcBlocked);
    initializer.registerRpc('bc_delete_account', rpcDeleteAccount);
    initializer.registerRpc('bc_link', rpcLink);
    initializer.registerRpc('bc_admin_tuning', rpcAdminTuning);
    initializer.registerRpc('bc_dev', rpcDev); // Refuses without BC_DEV=1; Nakama cannot register inside an `if`.
    initializer.registerAfterAuthenticateDevice(afterAuthenticateDevice);
    // Nakama answers any signed-in client directly, past our RPCs and their checks. What the game does not use is
    // refused, one line each: Nakama reads these calls from the source, so no loop and no `if`. Left open:
    // AuthenticateDevice, SessionRefresh; on the socket MatchJoin, MatchLeave, MatchDataSend, StatusFollow, StatusUnfollow.
    initializer.registerBeforeGetAccount(refuseDirect);
    initializer.registerBeforeGetMatchmakerStats(refuseDirect);
    initializer.registerBeforeUpdateAccount(refuseDirect);
    initializer.registerBeforeDeleteAccount(refuseDirect);
    initializer.registerBeforeAuthenticateApple(refuseDirect);
    initializer.registerBeforeAuthenticateCustom(refuseDirect);
    initializer.registerBeforeAuthenticateEmail(refuseDirect);
    initializer.registerBeforeAuthenticateFacebook(refuseDirect);
    initializer.registerBeforeAuthenticateFacebookInstantGame(refuseDirect);
    initializer.registerBeforeAuthenticateGameCenter(refuseDirect);
    initializer.registerBeforeAuthenticateGoogle(refuseDirect);
    initializer.registerBeforeAuthenticateSteam(refuseDirect);
    initializer.registerBeforeListChannelMessages(refuseDirect);
    initializer.registerBeforeListFriends(refuseDirect);
    initializer.registerBeforeListFriendsOfFriends(refuseDirect);
    initializer.registerBeforeAddFriends(refuseDirect);
    initializer.registerBeforeDeleteFriends(refuseDirect);
    initializer.registerBeforeBlockFriends(refuseDirect);
    initializer.registerBeforeImportFacebookFriends(refuseDirect);
    initializer.registerBeforeImportSteamFriends(refuseDirect);
    initializer.registerBeforeCreateGroup(refuseDirect);
    initializer.registerBeforeUpdateGroup(refuseDirect);
    initializer.registerBeforeDeleteGroup(refuseDirect);
    initializer.registerBeforeJoinGroup(refuseDirect);
    initializer.registerBeforeLeaveGroup(refuseDirect);
    initializer.registerBeforeAddGroupUsers(refuseDirect);
    initializer.registerBeforeBanGroupUsers(refuseDirect);
    initializer.registerBeforeKickGroupUsers(refuseDirect);
    initializer.registerBeforePromoteGroupUsers(refuseDirect);
    initializer.registerBeforeDemoteGroupUsers(refuseDirect);
    initializer.registerBeforeListGroupUsers(refuseDirect);
    initializer.registerBeforeListUserGroups(refuseDirect);
    initializer.registerBeforeListGroups(refuseDirect);
    initializer.registerBeforeDeleteLeaderboardRecord(refuseDirect);
    initializer.registerBeforeDeleteTournamentRecord(refuseDirect);
    initializer.registerBeforeListLeaderboardRecords(refuseDirect);
    initializer.registerBeforeWriteLeaderboardRecord(refuseDirect);
    initializer.registerBeforeListLeaderboardRecordsAroundOwner(refuseDirect);
    initializer.registerBeforeLinkApple(refuseDirect);
    initializer.registerBeforeLinkCustom(refuseDirect);
    initializer.registerBeforeLinkDevice(refuseDirect);
    initializer.registerBeforeLinkEmail(refuseDirect);
    initializer.registerBeforeLinkFacebook(refuseDirect);
    initializer.registerBeforeLinkFacebookInstantGame(refuseDirect);
    initializer.registerBeforeLinkGameCenter(refuseDirect);
    initializer.registerBeforeLinkGoogle(refuseDirect);
    initializer.registerBeforeLinkSteam(refuseDirect);
    initializer.registerBeforeListMatches(refuseDirect);
    initializer.registerBeforeListNotifications(refuseDirect);
    initializer.registerBeforeDeleteNotifications(refuseDirect);
    initializer.registerBeforeListStorageObjects(refuseDirect);
    initializer.registerBeforeReadStorageObjects(refuseDirect);
    initializer.registerBeforeWriteStorageObjects(refuseDirect);
    initializer.registerBeforeDeleteStorageObjects(refuseDirect);
    initializer.registerBeforeJoinTournament(refuseDirect);
    initializer.registerBeforeListTournamentRecords(refuseDirect);
    initializer.registerBeforeListTournaments(refuseDirect);
    initializer.registerBeforeWriteTournamentRecord(refuseDirect);
    initializer.registerBeforeListTournamentRecordsAroundOwner(refuseDirect);
    initializer.registerBeforeUnlinkApple(refuseDirect);
    initializer.registerBeforeUnlinkCustom(refuseDirect);
    initializer.registerBeforeUnlinkDevice(refuseDirect);
    initializer.registerBeforeUnlinkEmail(refuseDirect);
    initializer.registerBeforeUnlinkFacebook(refuseDirect);
    initializer.registerBeforeUnlinkFacebookInstantGame(refuseDirect);
    initializer.registerBeforeUnlinkGameCenter(refuseDirect);
    initializer.registerBeforeUnlinkGoogle(refuseDirect);
    initializer.registerBeforeUnlinkSteam(refuseDirect);
    initializer.registerBeforeGetUsers(refuseDirect);
    initializer.registerBeforeValidatePurchaseApple(refuseDirect);
    initializer.registerBeforeValidateSubscriptionApple(refuseDirect);
    initializer.registerBeforeValidatePurchaseGoogle(refuseDirect);
    initializer.registerBeforeValidateSubscriptionGoogle(refuseDirect);
    initializer.registerBeforeValidatePurchaseHuawei(refuseDirect);
    initializer.registerBeforeValidatePurchaseFacebookInstant(refuseDirect);
    initializer.registerBeforeListSubscriptions(refuseDirect);
    initializer.registerBeforeGetSubscription(refuseDirect);
    initializer.registerBeforeListParties(refuseDirect);
    initializer.registerBeforeEvent(refuseDirect);
    initializer.registerRtBefore('ChannelJoin', refuseDirect);
    initializer.registerRtBefore('ChannelLeave', refuseDirect);
    initializer.registerRtBefore('ChannelMessageSend', refuseDirect);
    initializer.registerRtBefore('ChannelMessageUpdate', refuseDirect);
    initializer.registerRtBefore('ChannelMessageRemove', refuseDirect);
    initializer.registerRtBefore('MatchCreate', refuseDirect);
    initializer.registerRtBefore('MatchmakerAdd', refuseDirect);
    initializer.registerRtBefore('MatchmakerRemove', refuseDirect);
    initializer.registerRtBefore('PartyCreate', refuseDirect);
    initializer.registerRtBefore('PartyJoin', refuseDirect);
    initializer.registerRtBefore('PartyLeave', refuseDirect);
    initializer.registerRtBefore('PartyPromote', refuseDirect);
    initializer.registerRtBefore('PartyAccept', refuseDirect);
    initializer.registerRtBefore('PartyRemove', refuseDirect);
    initializer.registerRtBefore('PartyClose', refuseDirect);
    initializer.registerRtBefore('PartyJoinRequestList', refuseDirect);
    initializer.registerRtBefore('PartyMatchmakerAdd', refuseDirect);
    initializer.registerRtBefore('PartyMatchmakerRemove', refuseDirect);
    initializer.registerRtBefore('PartyDataSend', refuseDirect);
    initializer.registerRtBefore('PartyUpdate', refuseDirect);
    initializer.registerRtBefore('StatusUpdate', refuseDirect);
    ensureTuningStored(nk, logger);
    var tuning = loadTuning(ctx, nk, logger);
    if (devAllowed(ctx.env))
        logger.warn('dev tools are ON (BC_DEV=1): any player can give themself chips and levels');
    logger.info('bluffcards module loaded tuning=%s search=%d bot_scale=%d', JSON.stringify(tuning.overrides), tuning.values.searchSec, tuning.values.botDelayScale);
};
