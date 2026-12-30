class_name ContractStrip
extends Button

## «Контракты дня» at the foot of the own card of the result: envelope, three goals after this game,
## chevron. The whole strip opens the window of a live result; for a game from «Игры» it is a still
## picture. The height never changes: only what is inside moves. Progress is a server's fact, shown as it came.

## A goal has just been finished on screen.
signal ev_done

@export var contracts: DailyContracts
@export_group("Nodes")
@export var cells: Array[ContractCell] = []
@export var chevron: Control
@export var glow: CanvasItem
@export_group("Feel")
@export var fill_sec: float = 0.34
## Pause between the end of `held` and the first step.
@export var release_sec: float = 0.25

## The goals wait with their first step until this is off (a window stands over them).
var held: bool = false:
	set(value):
		held = value
		if _tween != null and _tween.is_valid():
			if held:
				_tween.pause()
			else:
				_tween.play()
				# The wait for the bar is long over: only a breath after the window is left of it.
				_tween.custom_step(maxf(0.0, _wait_sec - release_sec - _tween.get_total_elapsed_time()))
var _wait_sec: float = 0.0
var _shown: String = ""
var _tween: Tween


## `result` = the result of the view. `live` = the strip leads to the window. `fresh` is asked once, when
## the steps come: true = play them, `delay` seconds later.
func setup(result: Dictionary, live: bool, fresh: Callable, delay: float) -> void:
	var data: Variant = result.get("contracts")
	var waiting := live and bool(result.get("contracts_pending", false))
	var steps := DailyContracts.goals_of(data.get("steps") if data is Dictionary else null)
	visible = not steps.is_empty() or waiting
	chevron.visible = live
	disabled = not live
	mouse_filter = Control.MOUSE_FILTER_PASS if live else Control.MOUSE_FILTER_IGNORE
	focus_mode = Control.FOCUS_ALL if live else Control.FOCUS_NONE
	glow.visible = live and contracts.can_open_chest()
	if not visible:
		return
	if steps.is_empty():
		if _shown.is_empty():
			for cell in cells:
				cell.show_waiting()
		return
	var key := str(steps)
	if key == _shown:
		return # A repeated view must not stop or replay what is on screen.
	_shown = key
	if _tween != null:
		_tween.kill()
		_tween = null
	var play: bool = live and fresh.call()
	for i in cells.size():
		cells[i].visible = i < steps.size()
		if cells[i].visible:
			cells[i].show_step(steps[i], int(steps[i]["before" if play else "after"]))
	if play and is_inside_tree() and steps.any(func(s: Dictionary) -> bool: return int(s["after"]) > int(s["before"])):
		_tween = create_tween().set_trans(Tween.TRANS_SINE)
		_wait_sec = maxf(0.01, delay)
		_tween.tween_interval(_wait_sec)
		for i in mini(cells.size(), steps.size()):
			cells[i].play(_tween, fill_sec, ev_done.emit)
		if held:
			_tween.pause()


func show_glow() -> void:
	glow.visible = not disabled and contracts.can_open_chest()
