class_name Tilt
extends Resource

## How far the device is leaned from the way it was held a moment ago: a live value for parallax. The
## lean gathers the turns of the device and slowly comes back to zero, so any way of holding it is the
## middle. A `TiltSource` writes it, a view reads `lean` every frame and says when it needs it (`watch`).

@export_group("Feel")
## The lean is full after a turn of this many degrees.
@export_range(2.0, 60.0) var full_angle_deg: float = 14.0
## Seconds in which a held lean fades to about a third: the new way of holding becomes the middle.
@export_range(0.5, 30.0) var return_sec: float = 4.5
## Seconds the shown lean lags behind the device (takes the sensor's tremble away).
@export_range(0.0, 1.0) var smooth_sec: float = 0.16

## x: the right edge turned away from the viewer, y: the top turned towards the viewer; length ≤ 1.
var lean: Vector2 = Vector2.ZERO
## A view on screen needs the lean; otherwise no sensor is read.
var wanted: bool:
	get:
		return not _viewers.is_empty()

var _angle: Vector2 = Vector2.ZERO
## Instance ids of the views on screen.
var _viewers: Dictionary[int, bool] = {}


## This view needs the lean from now on, or does not any more (hidden, left).
func watch(viewer: Object, on: bool) -> void:
	if on:
		_viewers[viewer.get_instance_id()] = true
	else:
		_viewers.erase(viewer.get_instance_id())


## The device has turned by `turn` (radians around its own axes: x to the right, y up, z to the viewer).
func turned(turn: Vector3, delta: float) -> void:
	var full := deg_to_rad(full_angle_deg)
	_angle = (_angle + Vector2(turn.y, turn.x)).limit_length(full) * exp(-delta / return_sec)
	_follow(_angle / full, delta)


## The lean is known as it is (a pointer instead of a sensor).
func leaned(to: Vector2, delta: float) -> void:
	_angle = Vector2.ZERO
	_follow(to.limit_length(1.0), delta)


func reset() -> void:
	_angle = Vector2.ZERO
	lean = Vector2.ZERO


func _follow(to: Vector2, delta: float) -> void:
	lean = lean.lerp(to, 1.0 - exp(-delta / smooth_sec) if smooth_sec > 0.0 else 1.0)
