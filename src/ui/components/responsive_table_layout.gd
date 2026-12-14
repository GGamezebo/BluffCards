@tool
extends Container

## Presentation only. Keep the same controls alive across window resizes.
@export var wide_min_width: float = 1600.0
@export var stage_max_width: float = 1200.0
@export var side_width: float = 320.0
@export var gutter: float = 24.0
@export var stage_min_width: float = 720.0
@export var panel_height: float = 400.0

func _notification(what: int) -> void:
	if what != NOTIFICATION_SORT_CHILDREN or get_child_count() < 3:
		return
	var left := get_node("SideLeft") as Control
	var main := get_node("Main") as Control
	var right := get_node("SideRight") as Control
	var panel_width := ceilf(maxf(side_width, maxf(left.get_combined_minimum_size().x, right.get_combined_minimum_size().x)))
	var available := size.x - 2.0 * panel_width - 4.0 * gutter
	var required_height := maxf(left.get_combined_minimum_size().y, right.get_combined_minimum_size().y)
	var wide := size.x >= wide_min_width and available >= stage_min_width and size.y >= required_height + 2.0 * gutter
	left.visible = wide
	right.visible = wide
	var stage_width := minf(stage_max_width, available if wide else size.x)
	var x := (size.x - stage_width) * 0.5
	fit_child_in_rect(main, Rect2(x, 0, stage_width, size.y))
	if wide:
		var height := clampf(panel_height, required_height, size.y - 2.0 * gutter)
		var y := size.y - gutter - height
		fit_child_in_rect(left, Rect2(x - gutter - panel_width, y, panel_width, height))
		fit_child_in_rect(right, Rect2(x + stage_width + gutter, y, panel_width, height))
