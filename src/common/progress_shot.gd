class_name ProgressShot
extends RefCounted

## What one finished game gave to the player's level, as the server saved it (`result.progress`, server
## `ProgressShot`): read here, never recounted. `of()` = null when there is nothing to show or the numbers
## contradict each other.

var xp: int
var prestige: int
## {level, xp, xpNeed, prestigeNeed, prestige} with the thresholds of that moment.
var before: Dictionary
var after: Dictionary
## `after` is the last level: no next one.
var top: bool
var _parts: Array[Dictionary] = []


static func of(data: Variant) -> ProgressShot:
	if not data is Dictionary or not data.get("max") is bool or not data.get("parts") is Array:
		return null
	var shot := ProgressShot.new()
	shot.xp = _whole(data.get("xp"))
	shot.prestige = _whole(data.get("prestige"))
	if shot.xp < 0 or shot.prestige < 0 or shot.xp + shot.prestige == 0:
		return null
	shot.before = _point(data.get("before"))
	shot.after = _point(data.get("after"))
	shot.top = data["max"]
	if shot.before.is_empty() or shot.after.is_empty() or not shot._agrees():
		return null
	for item: Variant in data["parts"]:
		var part := _part(item)
		if part.is_empty():
			return null
		shot._parts.append(part)
	return shot


## The same numbers, in whatever order and number type they came.
func same_as(other: ProgressShot) -> bool:
	return xp == other.xp and prestige == other.prestige and top == other.top \
		and before == other.before and after == other.after and _parts == other._parts


## Nothing goes down, inside one level the threshold stays, only the last level has none.
func _agrees() -> bool:
	if top != (after["xpNeed"] == 0) or after["level"] < before["level"] or after["prestige"] < before["prestige"]:
		return false
	if after["level"] > before["level"]:
		return before["xpNeed"] > 0
	return after["xpNeed"] == before["xpNeed"] and after["xp"] >= before["xp"]


## Several levels at once are one step.
func is_level_up() -> bool:
	return int(after["level"]) > int(before["level"])


## Filled part of the bar, 0..1; the last level has no next one and stays full.
static func share_of(point: Dictionary) -> float:
	var need := int(point["xpNeed"])
	return 1.0 if need <= 0 else clampf(float(point["xp"]) / need, 0.0, 1.0)


## The experience is there, the level waits for prestige.
static func waits_for_prestige(point: Dictionary) -> bool:
	return int(point["xpNeed"]) > 0 and int(point["xp"]) >= int(point["xpNeed"]) and int(point["prestige"]) < int(point["prestigeNeed"])


## Reasons for the cloud, one per line.
func words() -> String:
	var lines: PackedStringArray = []
	for part in _parts:
		lines.append("%s  +%d" % [_reason(part), part["xp"]])
	if prestige > 0:
		lines.append("%s  +%d" % [_say("Престиж"), prestige])
	if waits_for_prestige(after):
		lines.append(_say("Для уровня %d нужен престиж") % (int(after["level"]) + 1))
	return "\n".join(lines)


static func _reason(part: Dictionary) -> String:
	match part["id"]:
		"finish":
			return _say("Партия сыграна")
		"place":
			return _say("%d место") % part["place"]
		"caught":
			return _say("Раскрытый блеф × %d") % part["count"]
	return _say("Бонус")


## Empty = not a possible point. A level without a threshold is the last one: nothing is counted in it. A
## full level that asks for no more prestige would have been passed.
static func _point(data: Variant) -> Dictionary:
	if not data is Dictionary:
		return {}
	var out := {}
	for key: String in ["level", "xp", "xpNeed", "prestigeNeed", "prestige"]:
		out[key] = _whole(data.get(key))
		if out[key] < 0:
			return {}
	if out["level"] < 1:
		return {}
	if out["xpNeed"] == 0:
		return out if out["xp"] == 0 and out["prestigeNeed"] == 0 else {}
	return out if out["xp"] < out["xpNeed"] or waits_for_prestige(out) and out["xp"] == out["xpNeed"] else {}


## Empty = broken. An unknown `id` is a reason of a newer server.
static func _part(data: Variant) -> Dictionary:
	if not data is Dictionary or not data.get("id") is String:
		return {}
	var out := {"id": data["id"], "xp": _whole(data.get("xp"))}
	if out["xp"] < 0:
		return {}
	var own: String = {"place": "place", "caught": "count"}.get(out["id"], "")
	if not own.is_empty():
		out[own] = _whole(data.get(own))
		if out[own] < 1:
			return {}
	return out


## A whole number of the server, 0 and up; JSON brings it as a float. -1 = anything else.
static func _whole(value: Variant) -> int:
	if value is int:
		return maxi(value, -1)
	if value is float and is_finite(value) and value >= 0.0 and value <= 9.0e15 and value == floorf(value):
		return int(value)
	return -1


static func _say(text: String) -> String:
	return String(TranslationServer.translate(text))
