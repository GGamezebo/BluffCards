class_name ButtonFeedback
extends Node

## Hover / press feedback for one button: lit while the mouse is over it, shrunk while held.
## The owner scene places it next to the button and fills the exports; it only drives the listed nodes.

## Button whose hover and press drive the feedback.
@export var button: BaseButton
## Node brightened while lit and shrunk while pressed; empty = the button itself.
@export var target: Control
## Multiplier on `target.modulate` while lit (above 1 = brighter).
@export var lit_modulate := Color(1.1, 1.1, 1.1)
## `target` scale while the button is held down (around its centre).
@export var pressed_scale := 0.985
## Seconds to ease into and out of a state.
@export var fade_sec := 0.12
## Shown only while lit (e.g. a gold fill under an arrow).
@export var lit_show: Array[CanvasItem] = []
## Recoloured with `lit_tint` (self_modulate) while lit.
@export var lit_tinted: Array[CanvasItem] = []
@export var lit_tint := Color(0.169, 0.106, 0.043)

var _hovered := false
var _lit := false
var _base_modulate := Color.WHITE
var _base_tints: Array[Color] = []
var _tween: Tween


func _ready() -> void:
	if button == null:
		return
	if target == null:
		target = button
	_base_modulate = target.modulate
	target.pivot_offset_ratio = Vector2(0.5, 0.5)
	for node in lit_tinted:
		_base_tints.append(node.self_modulate)
	button.mouse_entered.connect(_set_hovered.bind(true))
	button.mouse_exited.connect(_set_hovered.bind(false))
	button.button_down.connect(_refresh)
	button.button_up.connect(_refresh)
	button.visibility_changed.connect(_set_hovered.bind(false))
	_apply(false, false, true)


func is_lit() -> bool:
	return _lit


func _set_hovered(value: bool) -> void:
	_hovered = value
	_refresh()


func _refresh() -> void:
	var lit := not button.disabled and _hovered
	_apply(lit, lit and button.is_pressed() and not button.toggle_mode, false)


func _apply(lit: bool, pressed: bool, instant: bool) -> void:
	_lit = lit
	for node in lit_show:
		node.visible = lit
	for i in lit_tinted.size():
		lit_tinted[i].self_modulate = lit_tint if lit else _base_tints[i]
	var modulate := _base_modulate * lit_modulate if lit else _base_modulate
	var scale := Vector2.ONE * (pressed_scale if pressed else 1.0)
	if _tween:
		_tween.kill()
	if instant or not is_inside_tree():
		target.modulate = modulate
		target.scale = scale
		return
	_tween = create_tween().set_parallel().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	_tween.tween_property(target, "modulate", modulate, fade_sec)
	_tween.tween_property(target, "scale", scale, fade_sec)
