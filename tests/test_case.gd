class_name TestCase
extends RefCounted

## Base for headless tests. Methods named `test_*` are run by `tests/run_all.gd`.

## Set by the runner so tests can build scenes.
var tree: SceneTree
var failures: Array[String] = []
var checks: int = 0
var _current: String = ""


func begin(test_name: String) -> void:
	_current = test_name


func expect(condition: bool, message: String) -> void:
	checks += 1
	if not condition:
		failures.append("%s: %s" % [_current, message])


func expect_eq(actual: Variant, expected: Variant, message: String) -> void:
	checks += 1
	if actual != expected:
		failures.append("%s: %s (got %s, expected %s)" % [_current, message, str(actual), str(expected)])


## Controls under a scroll that would swallow a finger swipe (`mouse_filter` Stop).
func swipe_blockers(scroll: ScrollContainer) -> Array[String]:
	var out: Array[String] = []
	for node in scroll.get_child(0).find_children("*", "Control", true, false):
		var control := node as Control
		if control.is_visible_in_tree() and control.mouse_filter == Control.MOUSE_FILTER_STOP:
			out.append(str(scroll.get_path_to(control)))
	return out


## One finger on `control`, moved by `travel` px down the screen (0 = a tap): the touch events and the
## mouse events the engine emulates from them on a phone.
func finger(control: Control, travel: float) -> void:
	var viewport := control.get_viewport()
	var at := control.get_global_rect().get_center()
	finger_touch(viewport, at, true)
	await tree.process_frame
	var steps := 8
	for i in (steps if travel != 0.0 else 0):
		var by := Vector2(0.0, travel / steps)
		at += by
		var drag := InputEventScreenDrag.new()
		drag.position = at
		drag.relative = by
		viewport.push_input(drag, true)
		var motion := InputEventMouseMotion.new()
		motion.device = InputEvent.DEVICE_ID_EMULATION
		motion.button_mask = MOUSE_BUTTON_MASK_LEFT
		motion.position = at
		motion.relative = by
		viewport.push_input(motion, true)
		await tree.process_frame
	finger_touch(viewport, at, false)
	await tree.process_frame


func finger_touch(viewport: Viewport, at: Vector2, pressed: bool) -> void:
	var touch := InputEventScreenTouch.new()
	touch.position = at
	touch.pressed = pressed
	viewport.push_input(touch, true)
	var button := InputEventMouseButton.new()
	button.device = InputEvent.DEVICE_ID_EMULATION
	button.button_index = MOUSE_BUTTON_LEFT
	button.button_mask = MOUSE_BUTTON_MASK_LEFT if pressed else 0
	button.position = at
	button.pressed = pressed
	viewport.push_input(button, true)
