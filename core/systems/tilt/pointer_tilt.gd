class_name PointerTilt
extends TiltSource

## A screen without sensors: the mouse in the middle = no lean, at the edge = full.


func _read(delta: float) -> void:
	var area := _tree.root.get_visible_rect()
	tilt.leaned((_tree.root.get_mouse_position() / area.size) * 2.0 - Vector2.ONE, delta)
