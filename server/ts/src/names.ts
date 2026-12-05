// Player names: checking a chosen name and random «Хитрый Лис» suggestions (pure functions).

/** Parts a name may not contain (lowercase, «ё» read as «е»). Moderation list: extend it from reports. */
var NAME_BANNED = [
  'хуй', 'хуе', 'хуи', 'пизд', 'ебат', 'ебан', 'ебал', 'ебуч', 'еблан', 'бляд', 'блят', 'мудак', 'мудил',
  'пидор', 'пидар', 'залуп', 'шлюх', 'fuck', 'shit', 'bitch', 'admin', 'админ', 'модератор',
];

// Characters are checked by their codes: explicit ranges, no dependence on the regex engine of
// Nakama's JS runtime.

function isNameLetter(code: number): boolean {
  return (code >= 65 && code <= 90) || (code >= 97 && code <= 122) // A-Z a-z
    || (code >= 0x410 && code <= 0x44f) || code === 0x401 || code === 0x451; // А-я Ё ё
}

/** Letters, digits, space, dot, dash, underscore. */
function isNameChar(code: number): boolean {
  return isNameLetter(code) || (code >= 48 && code <= 57) || code === 32 || code === 46 || code === 45 || code === 95;
}

function nameCharsOk(name: string): boolean {
  var letter = false;
  for (var i = 0; i < name.length; i++) {
    var code = name.charCodeAt(i);
    if (!isNameChar(code)) return false;
    if (isNameLetter(code)) letter = true;
  }
  return letter;
}

/** Lowercase, «ё» → «е», separators dropped: «Х.у-Й» → «хуй». */
function plainName(text: string): string {
  var lower = text.toLowerCase().split('ё').join('е');
  var out = '';
  for (var i = 0; i < lower.length; i++) {
    var ch = lower.charAt(i);
    if (ch !== ' ' && ch !== '.' && ch !== '-' && ch !== '_') out += ch;
  }
  return out;
}

var NAME_ADJECTIVES = ['Хитрый', 'Ловкий', 'Тихий', 'Смелый', 'Хмурый', 'Весёлый', 'Мудрый', 'Быстрый',
  'Честный', 'Дерзкий', 'Сонный', 'Шустрый', 'Важный', 'Лукавый'];
var NAME_NOUNS_M = ['Лис', 'Кот', 'Барсук', 'Филин', 'Ёж', 'Енот', 'Волк', 'Ворон', 'Шулер', 'Джокер', 'Туз', 'Валет'];
var NAME_NOUNS_F = ['Лиса', 'Сова', 'Кошка', 'Белка', 'Рысь', 'Сорока', 'Дама', 'Выдра'];

interface NameCheck {
  name: string;
  /** '' when the name is fine, else name_short | name_long | name_chars | name_banned. */
  error: string;
}

/** Trimmed name with single spaces, or the reason it is refused. */
function checkName(raw: any, minLen: number, maxLen: number): NameCheck {
  var name = String(raw === undefined || raw === null ? '' : raw).replace(/\s+/g, ' ').trim();
  if (name.length < minLen) return {name: name, error: 'name_short'};
  if (name.length > maxLen) return {name: name, error: 'name_long'};
  if (!nameCharsOk(name)) return {name: name, error: 'name_chars'};
  var plain = plainName(name);
  for (var i = 0; i < NAME_BANNED.length; i++) {
    if (plain.indexOf(plainName(NAME_BANNED[i])) >= 0) return {name: name, error: 'name_banned'};
  }
  return {name: name, error: ''};
}

/** Feminine form of a hard-stem adjective: «Хитрый» → «Хитрая», «Тихий» → «Тихая». */
function feminine(adjective: string): string {
  var ending = adjective.slice(-2);
  return ending === 'ый' || ending === 'ий' || ending === 'ой' ? adjective.slice(0, -2) + 'ая' : adjective;
}

/** «Хитрый Лис» / «Хитрая Лиса»; `rand` returns [0, 1). */
function randomName(rand: () => number): string {
  var pick = function (list: string[]): string { return list[Math.floor(rand() * list.length) % list.length]; };
  var adjective = pick(NAME_ADJECTIVES);
  var total = NAME_NOUNS_M.length + NAME_NOUNS_F.length;
  if (Math.floor(rand() * total) < NAME_NOUNS_M.length) return adjective + ' ' + pick(NAME_NOUNS_M);
  return feminine(adjective) + ' ' + pick(NAME_NOUNS_F);
}
