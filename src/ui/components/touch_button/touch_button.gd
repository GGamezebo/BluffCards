class_name TouchButton
extends Button

## A button that also answers a finger a little beyond its drawn edges: rows of a tight dock stay 44 points
## tall for a finger on the smallest phone without growing on screen.

## Extra reach per side, design px: x left, y top, z right, w bottom.
@export var reach: Vector4 = Vector4.ZERO


func _has_point(point: Vector2) -> bool:
	return Rect2(Vector2.ZERO, size).grow_individual(reach.x, reach.y, reach.z, reach.w).has_point(point)
