@tool
class_name TurnGlow
extends Control

## Turn timer drawn as a glowing gold outline around the acting player's arch or the cut corners
## of the turn plate and action buttons. The outline melts from the top middle clockwise:
## `ratio` = time left (1 = whole outline, drawn as one closed line). The lines have flat ends: the
## two ends meet at the top middle, and round caps of the soft glow would overlap there into a bright
## dot. The script only feeds points to its Line2D nodes.

@export var track: Line2D
@export var glow: Line2D
@export var core: Line2D
## Radius of the two top corners; capped at half the width, so a big value makes an arch.
@export var corner_top: float = 22.0:
	set(value):
		corner_top = value
		_rebuild()
## Radius of the two bottom corners.
@export var corner_bottom: float = 22.0:
	set(value):
		corner_bottom = value
		_rebuild()
## How far the outline runs outside this control's rect (negative = inside). Set it, and the corner
## radii, so the line runs along the middle of the owner's own border: the border itself seems to
## glow, and where the time has melted it is the plain border again (the `Track` stays hidden).
@export var inset: float = 0.0:
	set(value):
		inset = value
		_rebuild()
## Segments per corner. One follows a chamfer (StyleBoxFlat.corner_detail = 1).
@export_range(1, 32) var corner_steps: int = 12:
	set(value):
		corner_steps = value
		_rebuild()
## One breath of the glow (brighter and back), seconds.
@export var pulse_sec: float = 0.9
## Peak brightness of a breath (a mild lift of the gold #E6BD69, never a white or red tint).
@export var pulse_color: Color = Color(1.1, 1.06, 1.0)
## Time left, 0…1.
@export_range(0.0, 1.0) var ratio: float = 1.0:
	set(value):
		ratio = clampf(value, 0.0, 1.0)
		_trim()

var _path := PackedVector2Array()
var _lengths := PackedFloat32Array()
var _pulse: Tween


func _ready() -> void:
	resized.connect(_rebuild)
	_rebuild()


func start_pulse() -> void:
	if _pulse != null and _pulse.is_valid():
		return
	_pulse = create_tween().set_loops()
	_pulse.tween_property(glow, "modulate", pulse_color, pulse_sec).set_trans(Tween.TRANS_SINE)
	_pulse.tween_property(glow, "modulate", Color.WHITE, pulse_sec).set_trans(Tween.TRANS_SINE)


func stop_pulse() -> void:
	if _pulse != null:
		_pulse.kill()
		_pulse = null
	if glow != null:
		glow.modulate = Color.WHITE


## The visible part of the outline (for tests and previews).
func shown_points() -> PackedVector2Array:
	return core.points if core != null else PackedVector2Array()


func _rebuild() -> void:
	if not is_node_ready() or track == null:
		return
	var rect := Rect2(Vector2.ZERO, size).grow(inset)
	if rect.size.x <= 0.0 or rect.size.y <= 0.0:
		return
	var half := minf(rect.size.x, rect.size.y) * 0.5
	var top := minf(corner_top, minf(rect.size.x * 0.5, rect.size.y))
	var bottom := minf(corner_bottom, half)
	if top + bottom > rect.size.y:
		bottom = maxf(0.0, rect.size.y - top)
	var l := rect.position.x
	var r := rect.end.x
	var t := rect.position.y
	var b := rect.end.y
	_path = PackedVector2Array([Vector2(rect.get_center().x, t)])
	# Clockwise from the top middle: top-right, bottom-right, bottom-left, top-left corners.
	_corner(Vector2(r - top, t + top), top, -PI * 0.5)
	_corner(Vector2(r - bottom, b - bottom), bottom, 0.0)
	_corner(Vector2(l + bottom, b - bottom), bottom, PI * 0.5)
	_corner(Vector2(l + top, t + top), top, PI)
	_path.append(_path[0])
	_lengths = PackedFloat32Array([0.0])
	for i in range(1, _path.size()):
		_lengths.append(_lengths[i - 1] + _path[i].distance_to(_path[i - 1]))
	# The track is the whole outline: one closed line, no seam at the top middle.
	track.points = _path.slice(0, _path.size() - 1)
	track.closed = true
	_trim()


## A quarter circle from `start` angle clockwise (screen y points down).
func _corner(center: Vector2, radius: float, start: float) -> void:
	var steps := maxi(1, corner_steps) if radius > 0.5 else 0
	for i in steps + 1:
		var a := start + PI * 0.5 * float(i) / maxf(1.0, steps)
		_path.append(center + Vector2(cos(a), sin(a)) * radius)


func _trim() -> void:
	if glow == null or core == null or _path.size() < 2:
		return
	var total := _lengths[_lengths.size() - 1]
	var from := (1.0 - ratio) * total
	var part := PackedVector2Array()
	# Full time: the whole outline as one closed line, so its two ends make no seam.
	var full := ratio >= 1.0
	glow.closed = full
	core.closed = full
	if full:
		part = _path.slice(0, _path.size() - 1)
	elif ratio > 0.0:
		for i in range(1, _path.size()):
			if _lengths[i] <= from:
				continue
			if part.is_empty():
				var seg := _lengths[i] - _lengths[i - 1]
				var t := (from - _lengths[i - 1]) / seg if seg > 0.0 else 0.0
				part.append(_path[i - 1].lerp(_path[i], t))
			part.append(_path[i])
	glow.points = part
	core.points = part
