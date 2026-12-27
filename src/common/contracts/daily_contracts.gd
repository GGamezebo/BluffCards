class_name DailyContracts
extends Resource

## «Контракты дня» as the server reported them last (RPC bc_contracts; shared live `.tres`, written only by
## the App/Online context). Screens read it and listen to `changed`. The clock runs from the server's time
## by a monotonic interval: the clock of the device changes nothing.

enum State {
	## Nothing came yet, or the last try failed.
	UNKNOWN,
	READY,
	## The server has no contracts (an older one, or switched off).
	OFF,
}

@export var state: State = State.UNKNOWN
## Server day, «2026-12-27».
@export var day: String = ""
## Grows with every change of the day: an older answer never replaces a newer one.
@export var rev: int = 0
## Three goals in a stable order: {id, kind, need, min, coins, have}.
@export var goals: Array[Dictionary] = []
@export var chest_coins: int = 0
## "closed" | "ready" | "claimed".
@export var chest: String = "closed"
## Seconds left when the scene runs alone (F6); the server's answer sets the real end.
@export var demo_seconds: int = 31336

## `Time.get_ticks_msec()` at the end of the day; 0 = unknown.
var _ends_at: int = 0


## False = the answer is older than what is already here.
func apply(data: Dictionary) -> bool:
	var new_day := str(data.get("day", ""))
	var new_rev := int(data.get("rev", 0))
	if state == State.READY and (new_day < day or new_day == day and new_rev < rev):
		return false
	state = State.READY
	day = new_day
	rev = new_rev
	goals = goals_of(data.get("goals"))
	var box: Dictionary = data.get("chest", {})
	chest_coins = int(box.get("coins", 0))
	chest = str(box.get("state", "closed"))
	_ends_at = Time.get_ticks_msec() + int(float(data.get("ends", 0)) - float(data.get("now", 0)))
	emit_changed()
	return true


## Another account, or a server without contracts.
func reset(to: State = State.UNKNOWN) -> void:
	state = to
	day = ""
	rev = 0
	goals = []
	chest_coins = 0
	chest = "closed"
	_ends_at = 0
	emit_changed()


func is_ready() -> bool:
	return state == State.READY


func can_open_chest() -> bool:
	return is_ready() and chest == "ready"


func done() -> Array[bool]:
	var out: Array[bool] = []
	for goal in goals:
		out.append(is_done(goal))
	return out


static func is_done(goal: Dictionary) -> bool:
	return int(goal.get("have", 0)) >= int(goal.get("need", 1))


## Whole seconds until the next set, never below 0.
func seconds_left() -> int:
	if _ends_at == 0:
		return demo_seconds
	return maxi(0, ceili((_ends_at - Time.get_ticks_msec()) / 1000.0))


static func clock(seconds: int) -> String:
	return "%02d:%02d:%02d" % [seconds / 3600, seconds / 60 % 60, seconds % 60]


## Goals or steps of the server with whole numbers (JSON brings floats).
static func goals_of(raw: Variant) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if raw is Array:
		for item: Variant in raw:
			if not item is Dictionary:
				continue
			var goal := {"id": str(item.get("id", "")), "kind": str(item.get("kind", ""))}
			for key: String in ["need", "min", "coins", "have", "before", "after"]:
				if item.has(key):
					goal[key] = int(item[key])
			goal["need"] = maxi(1, int(goal.get("need", 1)))
			out.append(goal)
	return out
