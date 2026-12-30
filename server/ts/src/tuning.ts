// Live settings (TUNING in config.ts): bounds and captions of every field and the pure checks
// behind RPC bc_admin_tuning and the per-table load (store.ts loadTuning). No Nakama calls here:
// npm test runs this file in node.

interface TuningField {
  key: string;
  /** Section of the admin panel. */
  group: string;
  label: string;
  /** Shown after the value: 'с' seconds, '×' multiplier, '' a count. */
  unit: string;
  min: number;
  max: number;
  /** Whole numbers only. */
  int: boolean;
}

/** Overrides (or any values) by Tuning key. */
type TuningValues = {[key: string]: number};

var TUNING_FIELDS: TuningField[] = [
  {key: 'searchSec', group: 'Поиск и ход', label: 'Поиск: ждать игроков, потом боты', unit: 'с', min: 3, max: 180, int: false},
  {key: 'turnSec', group: 'Поиск и ход', label: 'Таймер хода за общим столом', unit: 'с', min: 5, max: 120, int: false},
  {key: 'turnGraceSec', group: 'Поиск и ход', label: 'Запас к таймеру на анимации', unit: 'с', min: 0, max: 10, int: false},
  {key: 'offlineTurnSec', group: 'Поиск и ход', label: 'Отключившегося заменяют через', unit: 'с', min: 5, max: 300, int: false},
  {key: 'awaySkips', group: 'Поиск и ход', label: 'Пропусков подряд до «отошёл»', unit: '', min: 1, max: 10, int: true},
  {key: 'revealSec', group: 'Поиск и ход', label: 'Пауза на открытой карте', unit: 'с', min: 0.5, max: 10, int: false},
  {key: 'botMinSec', group: 'Боты', label: 'Раздумья бота: от', unit: 'с', min: 0, max: 30, int: false},
  {key: 'botMaxSec', group: 'Боты', label: 'Раздумья бота: до', unit: 'с', min: 0, max: 30, int: false},
  {key: 'autoMinSec', group: 'Боты', label: 'Ход за отошедшего: от', unit: 'с', min: 0, max: 10, int: false},
  {key: 'autoMaxSec', group: 'Боты', label: 'Ход за отошедшего: до', unit: 'с', min: 0, max: 10, int: false},
  {key: 'botDelayScale', group: 'Боты', label: 'Множитель всех задержек ботов', unit: '×', min: 0, max: 5, int: false},
  {key: 'botReactChance', group: 'Боты', label: 'Шанс реакции бота на вскрытие (0–1)', unit: '', min: 0, max: 1, int: false},
  {key: 'interludeSec', group: 'Стол', label: 'Пауза между раздачами серии', unit: 'с', min: 3, max: 120, int: false},
  {key: 'finishedSec', group: 'Стол', label: 'Стол открыт после конца', unit: 'с', min: 10, max: 600, int: false},
  {key: 'rematchSec', group: 'Стол', label: 'Реванш: сбор игроков (0 — выключен)', unit: 'с', min: 0, max: 60, int: false},
  {key: 'emptyRoomSec', group: 'Стол', label: 'Пустая комната закрывается через', unit: 'с', min: 5, max: 600, int: false},
  {key: 'reactGapSec', group: 'Реакции', label: 'Реакции: пауза между двумя', unit: 'с', min: 0, max: 30, int: false},
  {key: 'reactWindowSec', group: 'Реакции', label: 'Реакции: окно подсчёта', unit: 'с', min: 1, max: 120, int: false},
  {key: 'reactMax', group: 'Реакции', label: 'Реакции: не больше за окно', unit: '', min: 1, max: 20, int: true},
  {key: 'startingChips', group: 'Экономика', label: 'Фишки нового игрока', unit: '', min: 0, max: 100000, int: true},
  {key: 'awardCap', group: 'Экономика', label: 'Бонусы мастерства: не больше за партию (0 — выключены)', unit: '', min: 0, max: 20, int: true},
  {key: 'contracts', group: 'Контракты дня', label: 'Включены (1) или выключены (0)', unit: '', min: 0, max: 1, int: true},
  {key: 'contractEasy', group: 'Контракты дня', label: 'Лёгкая цель, фишки (с нового дня игрока)', unit: '', min: 0, max: 200, int: true},
  {key: 'contractMid', group: 'Контракты дня', label: 'Средняя цель, фишки (с нового дня игрока)', unit: '', min: 0, max: 200, int: true},
  {key: 'contractHard', group: 'Контракты дня', label: 'Сложная цель, фишки (с нового дня игрока)', unit: '', min: 0, max: 200, int: true},
  {key: 'contractChest', group: 'Контракты дня', label: 'Сундук за все три, фишки (с нового дня игрока)', unit: '', min: 0, max: 200, int: true},
  {key: 'clubGift', group: 'Подарок клуба', label: 'Включён (1) или выключен (0)', unit: '', min: 0, max: 1, int: true},
];

/** Pairs [low, high]: the value tables get for low may not exceed high. */
var TUNING_ORDER: string[][] = [['botMinSec', 'botMaxSec'], ['autoMinSec', 'autoMaxSec'], ['reactGapSec', 'reactWindowSec']];

function tuningField(key: string): TuningField | null {
  for (var i = 0; i < TUNING_FIELDS.length; i++) if (TUNING_FIELDS[i].key === key) return TUNING_FIELDS[i];
  return null;
}

/** Why a value does not fit its field: '' when it does. */
function tuningValueError(field: TuningField, value: any): string {
  if (typeof value !== 'number' || !isFinite(value)) return 'not_number';
  if (field.int && value % 1 !== 0) return 'not_integer';
  if (value < field.min || value > field.max) return 'out_of_range';
  return '';
}

function mergeTuning(base: Tuning, overrides: TuningValues): Tuning {
  var merged: any = {};
  for (var key in base) merged[key] = (base as any)[key];
  for (var k in overrides) merged[k] = overrides[k];
  return merged as Tuning;
}

/** The first order pair the values break, else null. */
function tuningOrderBroken(values: Tuning): string[] | null {
  for (var i = 0; i < TUNING_ORDER.length; i++) {
    var pair = TUNING_ORDER[i];
    if ((values as any)[pair[0]] > (values as any)[pair[1]]) return pair;
  }
  return null;
}

/** Code defaults with the local.yml presets (BC_*); a preset that does not fit is skipped and named in `problems`. */
function tuningBase(env: {[name: string]: string} | undefined, problems: string[]): Tuning {
  var base = mergeTuning(TUNING, {});
  if (!env) return base;
  for (var name in TUNING_ENV) {
    if (env[name] === undefined || env[name] === '') continue;
    var field = tuningField(TUNING_ENV[name]);
    var value = Number(env[name]);
    if (field && tuningValueError(field, value) === '') (base as any)[field.key] = value;
    else problems.push(name);
  }
  return base;
}

/** Stored overrides that still fit their fields and the order pairs (hand edits in the Nakama
 *  console are not checked); the rest is dropped and named in `dropped`. */
function cleanTuning(base: Tuning, stored: any): {overrides: TuningValues; dropped: string[]} {
  var overrides: TuningValues = {};
  var dropped: string[] = [];
  if (stored && typeof stored === 'object') {
    for (var key in stored) {
      var field = tuningField(key);
      if (field && tuningValueError(field, stored[key]) === '') overrides[key] = stored[key];
      else dropped.push(key);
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
    if (!removed) break; // the base itself breaks the pair: nothing stored to blame
    pair = tuningOrderBroken(mergeTuning(base, overrides));
  }
  return {overrides: overrides, dropped: dropped};
}

/** Applies a patch (key → number, or null to drop the override) to the overrides; a value equal
 *  to the base drops the override too. All or nothing: the first problem comes back in `error`
 *  (not_number, not_integer, out_of_range, unknown_key, min_over_max, bad_patch) with its key. */
function patchTuning(base: Tuning, overrides: TuningValues, patch: any): {overrides: TuningValues; error: string; key: string} {
  var next: TuningValues = {};
  for (var o in overrides) next[o] = overrides[o];
  if (!patch || typeof patch !== 'object' || patch instanceof Array) return {overrides: overrides, error: 'bad_patch', key: ''};
  for (var key in patch) {
    var field = tuningField(key);
    if (!field) return {overrides: overrides, error: 'unknown_key', key: key};
    var value = patch[key];
    if (value === null) {
      delete next[key];
      continue;
    }
    var problem = tuningValueError(field, value);
    if (problem) return {overrides: overrides, error: problem, key: key};
    if (value === (base as any)[key]) delete next[key];
    else next[key] = value;
  }
  var pair = tuningOrderBroken(mergeTuning(base, next));
  if (pair) return {overrides: overrides, error: 'min_over_max', key: pair[0]};
  return {overrides: next, error: '', key: ''};
}

/** What tables get differently after a change: [key, from, to] per field. */
function tuningChanges(base: Tuning, before: TuningValues, after: TuningValues): any[][] {
  var a = mergeTuning(base, before) as any;
  var b = mergeTuning(base, after) as any;
  var changes: any[][] = [];
  for (var i = 0; i < TUNING_FIELDS.length; i++) {
    var key = TUNING_FIELDS[i].key;
    if (a[key] !== b[key]) changes.push([key, a[key], b[key]]);
  }
  return changes;
}

/** One row per field for the admin panel: caption, bounds, the code default, the base (default +
 *  local.yml), the override (null when none) and the value new tables get. */
function tuningReport(base: Tuning, overrides: TuningValues): any[] {
  var merged = mergeTuning(base, overrides) as any;
  return TUNING_FIELDS.map(function (f) {
    return {
      key: f.key, group: f.group, label: f.label, unit: f.unit, min: f.min, max: f.max, int: f.int,
      'default': (TUNING as any)[f.key], base: (base as any)[f.key],
      override: f.key in overrides ? overrides[f.key] : null, value: merged[f.key],
    };
  });
}
