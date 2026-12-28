@tool
extends Container

## Mobile bottom navigation becomes a desktop rail; all window paths stay stable.
@export var wide_min_width: float = 1200.0
@export var rail_width: float = 240.0
@export var gap: float = 24.0

func _notification(what: int) -> void:
	if what != NOTIFICATION_SORT_CHILDREN or get_child_count() < 3:
		return
	var bar := get_node("AppBar") as Control
	var windows := get_node("Windows") as Control
	var dock := get_node("Dock") as BoxContainer
	var wide := size.x >= wide_min_width
	dock.vertical = wide
	# A window with its own header («Мой профиль») hides the bar: the room goes to the window.
	var bar_height := bar.get_combined_minimum_size().y if bar.visible else 0.0
	fit_child_in_rect(bar, Rect2(0, 0, size.x, bar_height))
	if wide:
		var top := bar_height + gap
		fit_child_in_rect(dock, Rect2(0, top, rail_width, dock.get_combined_minimum_size().y))
		fit_child_in_rect(windows, Rect2(rail_width + gap, top, size.x - rail_width - gap, size.y - top))
	else:
		var dock_height := dock.get_combined_minimum_size().y
		fit_child_in_rect(windows, Rect2(0, bar_height, size.x, maxf(0, size.y - bar_height - dock_height - 12)))
		fit_child_in_rect(dock, Rect2(0, size.y - dock_height, size.x, dock_height))
