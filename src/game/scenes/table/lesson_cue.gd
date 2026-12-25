class_name LessonCue
extends Control

## Comic caption of the first mission over the cloth: one short line for the player's move. It pops in
## under the rail, stays until the line changes and never takes input. The look is in the scene.

@export var plate: Control
@export var label: Label
## The plate stands this far under the rail's top middle (design pixels of the seats' scale).
@export var under_rail: float = 34.0
## Rest tilt of the plate.
@export var tilt_deg: float = -1.2
## A long line shrinks to keep this far from the screen's sides.
@export var side_gap: float = 14.0
## A new line pops in within this time, from this share of its size.
@export var pop_sec: float = 0.28
@export var pop_from: float = 0.6
## The caption fades away.
@export var fade_sec: float = 0.14

var _line: String = ""
var _apex := Vector2.ZERO
var _tween: Tween


func _ready() -> void:
	plate.resized.connect(_place)
	hide()


## `line` "" takes the caption away.
func say(line: String) -> void:
	if line == _line:
		return
	_line = line
	if _tween != null and _tween.is_valid():
		_tween.kill()
	_tween = create_tween().set_parallel()
	if line.is_empty():
		_tween.tween_property(plate, "modulate:a", 0.0, fade_sec)
		_tween.chain().tween_callback(hide)
		return
	label.text = line
	plate.reset_size()
	show()
	_place()
	plate.rotation_degrees = tilt_deg
	plate.modulate.a = 0.0
	plate.scale = Vector2.ONE * _fit() * pop_from
	_tween.tween_property(plate, "modulate:a", 1.0, pop_sec * 0.4)
	_tween.tween_property(plate, "scale", Vector2.ONE * _fit(), pop_sec).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


## `rail` = the rail's top middle on screen, `k` = the scale of the seats.
func place_at(rail: Vector2, k: float) -> void:
	_apex = rail + Vector2.DOWN * under_rail * k
	_place()


## Lower edge of the caption on screen, 0 without one.
func bottom() -> float:
	return 0.0 if _line.is_empty() else global_position.y + plate.position.y + plate.size.y


func _fit() -> float:
	return minf(1.0, (size.x - side_gap * 2.0) / maxf(1.0, plate.size.x))


func _place() -> void:
	plate.pivot_offset = plate.size * 0.5
	plate.position = _apex - global_position - plate.size * 0.5
