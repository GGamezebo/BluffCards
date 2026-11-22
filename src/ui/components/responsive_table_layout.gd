@tool
extends Container

## Presentation only. Keep the same controls alive across window resizes.
@export var wide_min_width: float = 1600.0
@export var stage_max_width: float = 1200.0
@export var side_width: float = 320.0
@export var gutter: float = 24.0

func _notification(what: int) -> void:
	if what != NOTIFICATION_SORT_CHILDREN or get_child_count() < 3:
		return
	var left := get_node("SideLeft") as Control
	var main := get_node("Main") as Control
	var right := get_node("SideRight") as Control
	var wide := size.x >= wide_min_width
	left.visible = wide
	right.visible = wide
	var available := size.x - (2.0 * (side_width + gutter) + gutter * 2.0 if wide else 0.0)
	var stage_width := minf(stage_max_width, available)
	var x := (size.x - stage_width) * 0.5
	fit_child_in_rect(main, Rect2(x, 0, stage_width, size.y))
	if wide:
		fit_child_in_rect(left, Rect2(x - gutter - side_width, 128, side_width, maxf(0, size.y - 160)))
		fit_child_in_rect(right, Rect2(x + stage_width + gutter, 128, side_width, maxf(0, size.y - 160)))
