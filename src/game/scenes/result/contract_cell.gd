class_name ContractCell
extends Control

## One goal in the strip of the result: sign, N/M or a check, a thin bar, chips that rise once when the
## game has just finished the goal.

@export var looks: ContractSet
@export_group("Nodes")
@export var icon_rect: TextureRect
@export var count: Label
@export var check: Control
@export var bar: GoalBar
@export var gain: Label
@export_group("Feel")
@export var pop_scale: float = 1.9
@export var pop_sec: float = 0.3
@export var gain_rise: float = 34.0
@export var gain_sec: float = 1.3
## A cell that waits for the server.
@export var dim: float = 0.35

var _step: Dictionary = {}


func show_waiting() -> void:
	_step = {}
	icon_rect.hide()
	count.hide()
	check.hide()
	gain.hide()
	bar.setup(1, 0)
	bar.modulate.a = dim


func show_step(step: Dictionary, have: int) -> void:
	_step = step
	icon_rect.texture = looks.of(str(step["kind"])).icon
	icon_rect.show()
	bar.modulate.a = 1.0
	gain.hide()
	_fill(have)
	_finish(have >= int(step["need"]))


## Before → after, appended to `tween`; `on_done` is called when the check falls.
func play(tween: Tween, fill_sec: float, on_done: Callable) -> void:
	var before := int(_step["before"])
	var after := int(_step["after"])
	if after <= before:
		return
	tween.tween_method(_fill, float(before), float(after), fill_sec)
	if after < int(_step["need"]):
		return
	tween.tween_callback(func() -> void:
		_finish(true)
		on_done.call()
		_pop())


## Longest the rising chips stay on screen: they have a tween of their own, the strip does not wait.
func _pop() -> void:
	check.pivot_offset = check.size * 0.5
	var tween := create_tween().set_parallel()
	tween.tween_property(check, "scale", Vector2.ONE, pop_sec).from(Vector2.ONE * pop_scale).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	if int(_step.get("coins", 0)) <= 0:
		return
	gain.text = "+%d" % int(_step["coins"])
	gain.show()
	var home := gain.position.y
	tween.tween_property(gain, "position:y", home - gain_rise, gain_sec).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tween.tween_property(gain, "modulate:a", 0.0, gain_sec * 0.35).from(1.0).set_delay(gain_sec * 0.65)
	tween.chain().tween_callback(func() -> void:
		gain.hide()
		gain.position.y = home)


func _fill(have: float) -> void:
	var need := int(_step["need"])
	bar.setup(need, have)
	count.text = "%d/%d" % [mini(floori(have + 0.001), need), need]


func _finish(done: bool) -> void:
	check.visible = done
	check.scale = Vector2.ONE
	count.visible = not done
