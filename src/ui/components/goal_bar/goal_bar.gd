class_name GoalBar
extends HBoxContainer

## Progress of a goal: a cell per step while there are few of them, one solid bar for a big number.
## Turns green once full.

@export var cell_scene: PackedScene
## Above this many steps the bar is solid.
@export_range(1, 12) var max_cells: int = 5
@export var open_look: StringName = &"NoirGoalCell"
@export var done_look: StringName = &"NoirGoalCellDone"

var need: int = 0
## Steps made; in between while it is being filled.
var value: float = 0.0:
	set(new_value):
		value = new_value
		_fill()


func setup(steps: int, have: float) -> void:
	var cells := steps if steps <= max_cells else 1
	if get_child_count() != cells:
		for child in get_children():
			remove_child(child)
			child.queue_free()
		for i in cells:
			add_child(cell_scene.instantiate())
	need = maxi(1, steps)
	value = have


func _fill() -> void:
	var cells := get_child_count()
	for i in cells:
		var cell := get_child(i) as ProgressBar
		cell.value = clampf(value / maxi(1, need) * cells - i, 0.0, 1.0)
		cell.theme_type_variation = done_look if value >= need else open_look
