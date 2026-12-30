class_name Cards
extends RefCounted

## Card ids and Russian wording (presentation only — the server owns the rules).
## Card = 0..51, rank = card / 4 (0 «2» … 12 «Т»), suit = card % 4 (♣ ♦ ♥ ♠).

const RANK_COUNT := 13
const LABELS: Array[String] = ["2", "3", "4", "5", "6", "7", "8", "9", "10", "В", "Д", "К", "Т"]
## Suits 1 (♦) and 2 (♥) are red.
const RED_SUITS: Array[int] = [1, 2]
## [nominative singular, genitive singular, genitive plural, feminine]
const NOUNS: Array = [
	["двойка", "двойки", "двоек", true],
	["тройка", "тройки", "троек", true],
	["четвёрка", "четвёрки", "четвёрок", true],
	["пятёрка", "пятёрки", "пятёрок", true],
	["шестёрка", "шестёрки", "шестёрок", true],
	["семёрка", "семёрки", "семёрок", true],
	["восьмёрка", "восьмёрки", "восьмёрок", true],
	["девятка", "девятки", "девяток", true],
	["десятка", "десятки", "десяток", true],
	["валет", "валета", "валетов", false],
	["дама", "дамы", "дам", true],
	["король", "короля", "королей", false],
	["туз", "туза", "тузов", false],
]
## Nominative plural: «это короли».
const PLURALS: Array[String] = ["двойки", "тройки", "четвёрки", "пятёрки", "шестёрки", "семёрки", "восьмёрки",
	"девятки", "десятки", "валеты", "дамы", "короли", "тузы"]
const SMALL_COUNTS := {1: ["Один", "Одна"], 2: ["Два", "Две"], 3: ["Три", "Три"], 4: ["Четыре", "Четыре"]}


static func rank_of(card: int) -> int:
	@warning_ignore("integer_division")
	return card / 4


static func suit_of(card: int) -> int:
	return card % 4


static func is_red(card: int) -> bool:
	return RED_SUITS.has(suit_of(card))


static func label(rank: int) -> String:
	return LABELS[rank] if rank >= 0 and rank < RANK_COUNT else "?"


## «Три короля», «Одна дама», «7 тузов».
static func claim_text(rank: int, count: int) -> String:
	if rank < 0 or rank >= RANK_COUNT:
		return ""
	var noun: Array = NOUNS[rank]
	if SMALL_COUNTS.has(count):
		var word: String = SMALL_COUNTS[count][1 if noun[3] else 0]
		return "%s %s" % [word, noun[0] if count == 1 else noun[1]]
	return "%d %s" % [count, noun_for(rank, count)]


## Noun agreeing with a number: 1 король, 2 короля, 5 королей, 21 король.
static func noun_for(rank: int, count: int) -> String:
	var noun: Array = NOUNS[rank]
	var n10 := count % 10
	var n100 := count % 100
	if n10 == 1 and n100 != 11:
		return noun[0]
	if n10 >= 2 and n10 <= 4 and (n100 < 12 or n100 > 14):
		return noun[1]
	return noun[2]


## The claimant's shout over the portrait: the rank alone, «Король!» for one card, «Короли!» for more
## (the cards on the table show how many).
static func shout(rank: int, count: int) -> String:
	if rank < 0 or rank >= RANK_COUNT or count <= 0:
		return ""
	var word: String = NOUNS[rank][0] if count == 1 else PLURALS[rank]
	return word.left(1).to_upper() + word.substr(1) + "!"


## Genitive plural for «Четвёрка королей».
static func plural(rank: int) -> String:
	return NOUNS[rank][2] if rank >= 0 and rank < RANK_COUNT else ""


## «4 места», «6 мест».
static func seats_word(count: int) -> String:
	return _counted(count, "место", "места", "мест")


## «4 игрока», «6 игроков».
static func players_word(count: int) -> String:
	return _counted(count, "игрок", "игрока", "игроков")


## «1 секунда», «20 секунд».
static func seconds_word(count: int) -> String:
	return _counted(count, "секунда", "секунды", "секунд")


## «4 взноса», «6 взносов».
static func fees_word(count: int) -> String:
	return _counted(count, "взнос", "взноса", "взносов")


## Bank shares by place, percent: «1-е место 55 %, 2-е 30 %, 3-е 15 %».
static func shares_text(shares: Array) -> String:
	var parts: PackedStringArray = []
	for i in shares.size():
		parts.append("%d-е%s %d %%" % [i + 1, " место" if i == 0 else "", int(shares[i])])
	return ", ".join(parts)


static func trophy_totals(cups: int, medals: int) -> String:
	return "%s · %s" % [_counted(cups, "кубок", "кубка", "кубков"), _counted(medals, "медаль", "медали", "медалей")]


static func reward_count(count: int) -> String:
	return _counted(count, "награда", "награды", "наград")


## «1 место», «2 места», «5 мест» from the three Russian plural forms.
static func _counted(count: int, one: String, few: String, many: String) -> String:
	var n10 := count % 10
	var n100 := count % 100
	if n10 == 1 and n100 != 11:
		return "%d %s" % [count, one]
	if n10 >= 2 and n10 <= 4 and (n100 < 12 or n100 > 14):
		return "%d %s" % [count, few]
	return "%d %s" % [count, many]


## Any number with its noun: counted(1204, ["фишка", "фишки", "фишек"]) = «1 204 фишки».
static func counted(count: int, forms: PackedStringArray) -> String:
	var words := _counted(count, forms[0], forms[1], forms[2])
	return "%s %s" % [chips(count), words.get_slice(" ", 1)]


## Millions in short for narrow places: «4,8 млн»; smaller amounts in full.
static func chips_short(amount: int) -> String:
	if amount < 1_000_000:
		return chips(amount)
	var thousand_million := amount >= 1_000_000_000
	var value := amount / (1_000_000_000.0 if thousand_million else 1_000_000.0)
	return "%s %s" % [("%.1f" % value).replace(".", ","), "млрд" if thousand_million else "млн"]


static func chips(amount: int) -> String:
	var text := str(absi(amount))
	var out := ""
	while text.length() > 3:
		out = " " + text.right(3) + out
		text = text.left(text.length() - 3)
	return ("-" if amount < 0 else "") + text + out
