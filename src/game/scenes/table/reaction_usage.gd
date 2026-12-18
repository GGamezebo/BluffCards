class_name ReactionUsage
extends Resource

## «Частые» of the reactions window: how often the player really uses each reaction, kept on the
## device. Every send fades all scores by `decay` and adds 1 to the reaction used, so new habits push
## the old ones out. Icons (emotions and throws) and phrases rank apart, so both always have places;
## places left empty take the defaults in order. Keys are `kind:id` (`emoji:2`, `phrase:4`, `throw:0`).
## One shared `.tres`: the table gets it via `@export` and calls `ensure_loaded()` before `top_*`.

## Usage file on the device.
@export var save_path: String = "user://reactions.cfg"
## Each send multiplies every score by this: lower = habits change faster.
@export_range(0.5, 1.0) var decay: float = 0.85
## Places for emotions and throws in «Частые».
@export_range(1, 12) var icon_slots: int = 6
## Places for phrases in «Частые».
@export_range(1, 8) var phrase_slots: int = 4
## First-run icons in order; they also fill the places nobody has earned yet.
@export var default_icons: PackedStringArray = PackedStringArray(["emoji:0", "emoji:1", "emoji:6", "emoji:7", "throw:0", "emoji:3"])
## First-run phrases in order; they also fill the places nobody has earned yet.
@export var default_phrases: PackedStringArray = PackedStringArray(["phrase:4", "phrase:1", "phrase:7", "phrase:0"])
## A score that fades below this is forgotten (keeps the file small).
@export var forget_below: float = 0.01

const _SECTION := "usage"
const _SCORES := "scores"

var _scores: Dictionary[String, float] = {}
var _loaded := false


static func key(kind: String, id: int) -> String:
	return "%s:%d" % [kind, id]


static func kind_of(reaction: String) -> String:
	return reaction.get_slice(":", 0)


static func id_of(reaction: String) -> int:
	return int(reaction.get_slice(":", 1))


## Loads the saved scores once; later calls do nothing.
func ensure_loaded() -> void:
	if _loaded:
		return
	_loaded = true
	_scores.clear()
	var config := ConfigFile.new()
	if config.load(save_path) != OK:
		return
	var saved: Variant = config.get_value(_SECTION, _SCORES, {})
	if saved is Dictionary:
		for k in saved:
			var value: Variant = saved[k]
			if k is String and (value is float or value is int) and float(value) > 0.0:
				_scores[k] = float(value)


## The player has sent `kind:id`: every score fades, this one grows; written to the device at once.
func record(kind: String, id: int) -> void:
	ensure_loaded()
	for k in _scores.keys():
		_scores[k] *= decay
		if _scores[k] < forget_below:
			_scores.erase(k)
	var used := key(kind, id)
	_scores[used] = _scores.get(used, 0.0) + 1.0
	save()


func score(kind: String, id: int) -> float:
	ensure_loaded()
	return _scores.get(key(kind, id), 0.0)


## Emotions and throws of «Частые», most used first.
## `known` (optional, key -> bool) drops keys of reactions that no longer exist.
func top_icons(known: Callable = Callable()) -> Array[String]:
	return _top(func(k: String) -> bool: return kind_of(k) != "phrase" and (not known.is_valid() or known.call(k)), default_icons, icon_slots)


## Phrases of «Частые», most used first.
func top_phrases(known: Callable = Callable()) -> Array[String]:
	return _top(func(k: String) -> bool: return kind_of(k) == "phrase" and (not known.is_valid() or known.call(k)), default_phrases, phrase_slots)


func save() -> Error:
	var config := ConfigFile.new()
	var data := {}
	for k in _scores:
		data[k] = _scores[k]
	config.set_value(_SECTION, _SCORES, data)
	return config.save(save_path)


## Used keys of the group by score (ties: default order, then key), then the unused defaults.
func _top(in_group: Callable, defaults: PackedStringArray, slots: int) -> Array[String]:
	ensure_loaded()
	var used: Array[String] = []
	for k in _scores:
		if in_group.call(k):
			used.append(k)
	used.sort_custom(func(a: String, b: String) -> bool:
		if not is_equal_approx(_scores[a], _scores[b]):
			return _scores[a] > _scores[b]
		var ra := _rank(defaults, a)
		var rb := _rank(defaults, b)
		return ra < rb if ra != rb else a < b)
	var out: Array[String] = []
	for k in used:
		if out.size() >= slots:
			return out
		out.append(k)
	for k in defaults:
		if out.size() >= slots:
			break
		if not out.has(k):
			out.append(k)
	return out


static func _rank(defaults: PackedStringArray, reaction: String) -> int:
	var at := defaults.find(reaction)
	return at if at >= 0 else defaults.size()
