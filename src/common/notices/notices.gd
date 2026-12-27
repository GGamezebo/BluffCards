class_name Notices
extends Resource

## News for the plaque of the main menu («Контракты дня»): short messages that may wait until the player is
## back there. Any context pushes, only the menu takes. Errors and answers to a tap stay toasts (`ev_toast`).

signal ev_pushed

## {text, target, until}: `target` = what a tap opens ("contracts", "games", "" = nothing),
## `until` = ticks msec after which it is no longer true, 0 = always.
var _waiting: Array[Dictionary] = []


func push(text: String, target: String = "", live_sec: float = 0.0) -> void:
	for notice in _waiting:
		if notice["text"] == text:
			return
	_waiting.append({"text": text, "target": target, "until": Time.get_ticks_msec() + int(live_sec * 1000.0) if live_sec > 0.0 else 0})
	ev_pushed.emit()


## The oldest one still true, {} = none.
func take() -> Dictionary:
	while not _waiting.is_empty():
		var notice: Dictionary = _waiting.pop_front()
		if notice["until"] == 0 or Time.get_ticks_msec() < notice["until"]:
			return notice
	return {}


## The player already looks at what these tell of.
func drop(target: String) -> void:
	_waiting = _waiting.filter(func(notice: Dictionary) -> bool: return notice["target"] != target)


func clear() -> void:
	_waiting.clear()
