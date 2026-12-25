extends Control

signal ev_shown

@onready var shade: ColorRect = $Shade
@onready var strip: CenterContainer = $Strip
@onready var caption: Label = $Strip/Caption

var _shown := {}
var _motion: Tween
var _clock := 0.0
var _rest_y := 0.0


func place_at(rail: Vector2, k: float) -> void:
	strip.pivot_offset = strip.size * 0.5
	strip.scale = Vector2.ONE * minf(1.0, k)
	strip.global_position = rail + Vector2.DOWN * 22.0 * k - strip.pivot_offset
	_rest_y = strip.position.y


func _slide(offset: float) -> void:
	strip.position.y = _rest_y + offset


func announce(key: StringName, line: String) -> bool:
	if _shown.has(key):
		return false
	_shown[key] = true
	dismiss()
	caption.text = line
	strip.modulate.a = 0.0
	shade.modulate.a = 0.0
	show()
	_motion = create_tween().set_parallel()
	_motion.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	_motion.tween_method(_slide, 12.0, 0.0, 0.22)
	_motion.tween_property(strip, "modulate:a", 1.0, 0.16)
	_motion.tween_property(shade, "modulate:a", 1.0, 0.13)
	_motion.tween_property(shade, "modulate:a", 0.0, 0.46).set_delay(0.2)
	_motion.tween_property(strip, "modulate:a", 0.0, 0.28).set_delay(2.1)
	if key == &"goal":
		_motion.tween_method(_tick, 0.0, 1.0, 2.1)
	_motion.chain().tween_callback(hide)
	ev_shown.emit()
	return true


func _tick(progress: float) -> void:
	_clock = progress
	queue_redraw()


func _draw() -> void:
	if _clock <= 0.0 or _clock >= 1.0:
		return
	var center := strip.position + strip.pivot_offset + Vector2.DOWN * 119.0
	var ink := Color("ffe6a9")
	ink.a = minf(1.0, minf(_clock, 1.0 - _clock) * 6.0)
	draw_circle(center, 65.0, Color(0.03, 0.11, 0.12, ink.a))
	draw_arc(center, 64.0, 0, TAU, 72, ink, 3.0, true)
	for i in 12:
		var ray := Vector2.UP.rotated(TAU * i / 12.0)
		draw_line(center + ray * 51.0, center + ray * 57.0, ink, 3.0, true)
	var angle := TAU * (1.0 - pow(1.0 - _clock, 2.0))
	draw_line(center, center + Vector2.UP.rotated(angle * 3.0) * 44.0, ink, 3.0, true)
	draw_line(center, center + Vector2.RIGHT.rotated(angle * 0.25) * 30.0, ink, 6.0, true)
	draw_circle(center, 5.0, ink)


func dismiss() -> void:
	_tick(0.0)
	if _motion:
		_motion.kill()
		_motion = null
	hide()


func reset() -> void:
	dismiss()
	_shown.clear()
