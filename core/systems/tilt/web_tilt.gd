class_name WebTilt
extends TiltSource

## The motion sensor of a phone browser: `deviceorientation` events of the page (Godot's web build has no
## sensors of its own). They come only to an HTTPS page. Safari on iOS gives them after its own question,
## which may be asked only from a tap: the first tap while a view wants the lean asks it, once.
## Works only where `JavaScriptBridge` exists, in a build without threads (a callback runs inside its event).

const LEAN_EVENT := "deviceorientation"
const TAP_EVENT := "touchend"

var _window: JavaScriptObject = null
## The class of the events; on iOS it holds `requestPermission`.
var _event_type: JavaScriptObject = null
var _asked: bool = false
var _on_lean := JavaScriptBridge.create_callback(_heard)
var _on_tap := JavaScriptBridge.create_callback(_ask)
var _on_answer := JavaScriptBridge.create_callback(_answered)
var _last: Vector3 = Vector3.ZERO
var _known: bool = false
## Turns heard since the last frame.
var _turn: Vector3 = Vector3.ZERO


func start(tree: SceneTree, p_tilt: Tilt) -> void:
	if not OS.has_feature("web"):
		return
	_window = JavaScriptBridge.get_interface("window")
	_event_type = _window.DeviceOrientationEvent
	if _event_type != null:
		super.start(tree, p_tilt)


func _begin() -> void:
	_known = false
	_turn = Vector3.ZERO
	_window.addEventListener(LEAN_EVENT, _on_lean)
	if not _asked and _event_type.requestPermission != null:
		_window.addEventListener(TAP_EVENT, _on_tap)


func _end() -> void:
	_window.removeEventListener(LEAN_EVENT, _on_lean)
	_window.removeEventListener(TAP_EVENT, _on_tap)


func _read(delta: float) -> void:
	tilt.turned(_turn, delta)
	_turn = Vector3.ZERO


func _ask(_args: Array) -> void:
	_window.removeEventListener(TAP_EVENT, _on_tap)
	_asked = true
	_event_type.requestPermission().then(_on_answer, _on_answer)


## A listener added before the answer may stay deaf: it is added anew.
func _answered(_args: Array) -> void:
	if _reading:
		_window.removeEventListener(LEAN_EVENT, _on_lean)
		_window.addEventListener(LEAN_EVENT, _on_lean)


func _heard(args: Array) -> void:
	var event: JavaScriptObject = args[0]
	if event.beta == null or event.gamma == null:
		return
	var angles := Vector3(float(event.alpha) if event.alpha != null else 0.0, float(event.beta), float(event.gamma))
	if _known:
		_turn += on_screen(turn_between(_last, angles), _screen_angle())
	_last = angles
	_known = true


func _screen_angle() -> float:
	var orientation: JavaScriptObject = _window.screen.orientation
	return float(orientation.angle) if orientation != null else 0.0


## Turn of the device (radians around its own axes) between two readings `alpha, beta, gamma` (degrees).
static func turn_between(from: Vector3, to: Vector3) -> Vector3:
	var turn := (_pose(from).inverse() * _pose(to)).normalized()
	if turn.w < 0.0:
		turn = -turn
	return turn.get_axis() * turn.get_angle() if turn.get_angle() > 0.00001 else Vector3.ZERO


## The same turn around the axes of a screen rotated by `angle` degrees (landscape).
static func on_screen(turn: Vector3, angle: float) -> Vector3:
	return turn.rotated(Vector3.BACK, deg_to_rad(angle)) if angle != 0.0 else turn


## The order of the specification: around z, then the new x, then the new y.
static func _pose(angles: Vector3) -> Quaternion:
	return Quaternion(Vector3.BACK, deg_to_rad(angles.x)) \
		* Quaternion(Vector3.RIGHT, deg_to_rad(angles.y)) * Quaternion(Vector3.UP, deg_to_rad(angles.z))
