class_name TiltSource
extends RefCounted

## Feeds a `Tilt` every frame while a view wants it. Usage: `source.start(tree, tilt)`, `source.stop()`.
## One subclass per kind of input; which one runs is the platform's choice.

var tilt: Tilt = null
var _tree: SceneTree = null
var _reading: bool = false


func start(tree: SceneTree, p_tilt: Tilt) -> void:
	if _tree != null or p_tilt == null:
		return
	_tree = tree
	tilt = p_tilt
	_tree.process_frame.connect(_on_frame)


func stop() -> void:
	if _tree == null:
		return
	_tree.process_frame.disconnect(_on_frame)
	_set_reading(false)
	_tree = null


func _on_frame() -> void:
	_set_reading(tilt.wanted)
	if _reading:
		_read(_tree.root.get_process_delta_time())


func _set_reading(on: bool) -> void:
	if on == _reading:
		return
	_reading = on
	if on:
		_begin()
	else:
		_end()
		tilt.reset()


func _begin() -> void:
	pass


func _end() -> void:
	pass


## One frame of input → `tilt.turned(...)` or `tilt.leaned(...)`.
func _read(_delta: float) -> void:
	pass
