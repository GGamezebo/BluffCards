class_name LessonCue
extends Control

## Masha's words over the cloth in the first mission: a speech bubble under her nameplate, its tail up
## to her, one short phrase at a time. While she explains something new (several steps), the table
## dims and a soft light slides to what the phrase is about; with the last phrase it is bright again.
## It never takes input: the player may move at any moment. The look is in the scene.

## The next phrase has come by itself (the first one and `settle` do not report).
signal ev_step

@export_group("Nodes")
@export var dim: ColorRect
@export var plate: Control
@export var label: Label
@export var tail: Node2D
@export_group("Place")
## The bubble stands this far under the rail's top middle (design pixels of the seats' scale).
@export var under_rail: float = 38.0
## A long line shrinks to keep this far from the screen's sides.
@export var side_gap: float = 12.0
@export_group("Pace")
## A phrase stays this long…
@export var phrase_sec: float = 0.9
## …and this much longer for each of its letters.
@export var letter_sec: float = 0.05
## A new phrase pops out of the tail within this time, from this share of its size.
@export var pop_sec: float = 0.3
@export var pop_from: float = 0.6
## The bubble fades away.
@export var fade_sec: float = 0.14
@export_group("Light")
## The table dims, brightens and the light moves within this time.
@export var light_sec: float = 0.55
## Radius of a spot: the half diagonal of what it shows, times this.
@export var spot_span: float = 1.9
## The same for the speaker's portrait: wide enough for the words over her head.
@export var speaker_span: float = 2.3

var _steps: Array = []
var _index: int = 0
var _apex := Vector2.ZERO
var _tween: Tween
var _pace: Tween
var _light: Tween
var _dimmed: bool = false
## Target and current holes of the dimmer: x, y, radius.
var _spot := Vector3.ZERO
var _speaker := Vector3.ZERO
var _spot_now := Vector3.ZERO
var _speaker_now := Vector3.ZERO


func _ready() -> void:
	plate.resized.connect(_place)
	dim.resized.connect(_fit_dim)
	_fit_dim()
	_set_holes(1.0, Vector3.ZERO, Vector3.ZERO)
	dim.modulate.a = 0.0
	plate.modulate.a = 0.0
	hide()


## Phrases in a row, each `{"text", "light"}`: `light` names what it is about, "" = the whole table.
## The last one stays until the next call; [] takes everything away.
func tell(steps: Array) -> void:
	if steps == _steps:
		return
	_steps = steps.duplicate(true)
	_index = 0
	if not _steps.is_empty():
		_say()
		return
	_stop(_pace)
	_stop(_tween)
	_tween = create_tween()
	_tween.tween_property(plate, "modulate:a", 0.0, fade_sec)
	_brighten()


## The player has begun a move: straight to the last phrase.
func settle() -> void:
	if _index < _steps.size() - 1:
		_index = _steps.size() - 1
		_say()


## The phrase on screen, {} without one.
func current() -> Dictionary:
	return _steps[_index] if _index < _steps.size() else {}


## What the phrase is about, "" = the whole table.
func light() -> String:
	return str(current().get("light", ""))


## Lights `spot` and the speaker (global rects) while the phrase is about something.
func light_up(spot: Rect2, speaker: Rect2) -> void:
	if light().is_empty() or not spot.has_area():
		_brighten()
		return
	var to := _hole(spot, spot_span)
	var face := _hole(speaker, speaker_span) if speaker.has_area() else Vector3.ZERO
	if _dimmed and to.is_equal_approx(_spot) and face.is_equal_approx(_speaker):
		return
	_spot = to
	_speaker = face
	# The first light opens in its place, the next ones slide over.
	var from := _spot_now if _dimmed else Vector3(to.x, to.y, 0.0)
	var from_face := _speaker_now if _dimmed else Vector3(face.x, face.y, 0.0)
	_dimmed = true
	show()
	_stop(_light)
	_light = create_tween().set_parallel().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_light.tween_property(dim, "modulate:a", 1.0, light_sec)
	_light.tween_method(_set_holes.bind(from, from_face), 0.0, 1.0, light_sec)


## `rail` = the rail's top middle on screen, `k` = the scale of the seats.
func place_at(rail: Vector2, k: float) -> void:
	_apex = rail + Vector2.DOWN * under_rail * k
	_place()


## Lower edge of the bubble on screen, 0 without one.
func bottom() -> float:
	return 0.0 if _steps.is_empty() else global_position.y + plate.position.y + plate.size.y


func _say() -> void:
	label.text = str(current()["text"])
	plate.reset_size()
	show()
	_place()
	plate.modulate.a = 0.0
	plate.scale = Vector2.ONE * _fit() * pop_from
	_stop(_tween)
	_tween = create_tween().set_parallel()
	_tween.tween_property(plate, "modulate:a", 1.0, pop_sec * 0.4)
	_tween.tween_property(plate, "scale", Vector2.ONE * _fit(), pop_sec).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_stop(_pace)
	if _index < _steps.size() - 1:
		_pace = create_tween()
		_pace.tween_interval(phrase_sec + label.text.length() * letter_sec)
		_pace.tween_callback(_next)


func _next() -> void:
	_index += 1
	_say()
	ev_step.emit()


func _brighten() -> void:
	if _dimmed:
		_dimmed = false
		_stop(_light)
		_light = create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
		_light.tween_property(dim, "modulate:a", 0.0, light_sec)


func _hole(rect: Rect2, span: float) -> Vector3:
	var to_local := dim.get_global_transform().affine_inverse()
	var at := to_local * rect.get_center()
	return Vector3(at.x, at.y, rect.size.length() * 0.5 * to_local.get_scale().x * span)


func _set_holes(t: float, from: Vector3, from_face: Vector3) -> void:
	_spot_now = from.lerp(_spot, t)
	_speaker_now = from_face.lerp(_speaker, t)
	var look := dim.material as ShaderMaterial
	look.set_shader_parameter("hole_a", _spot_now)
	look.set_shader_parameter("hole_b", _speaker_now)


func _fit_dim() -> void:
	(dim.material as ShaderMaterial).set_shader_parameter("rect_size", dim.size)


func _fit() -> float:
	return minf(1.0, (size.x - side_gap * 2.0) / maxf(1.0, plate.size.x))


func _place() -> void:
	tail.position = Vector2(plate.size.x * 0.5, 0.0)
	plate.pivot_offset = tail.position
	plate.position = _apex - global_position - plate.size * 0.5


static func _stop(tween: Tween) -> void:
	if tween != null and tween.is_valid():
		tween.kill()
