@tool
extends Container

## The club illustration and play options share a row on a wide canvas.
## Compact layout uses the authored child order. No duplicate buttons or signals.
## Children keep small minimum heights so the home always fits without scrolling; the height left
## over goes to children with the vertical expand flag, split by their `size_flags_stretch_ratio`
## (the hero art takes most of it on tall phones).
@export var wide_min_width: float = 1300.0
@export var gap: float = 24.0

func _ready() -> void:
	resized.connect(func() -> void:
		update_minimum_size()
		queue_sort()
	)

func _get_minimum_size() -> Vector2:
	var height := 0.0
	for child in get_children():
		if child is Control and child.visible and (size.x < wide_min_width or child.name != &"Hero"):
			height += child.get_combined_minimum_size().y
	if size.x >= wide_min_width:
		height = maxf(700.0, height + gap * 2)
	return Vector2(0, height)

func _notification(what: int) -> void:
	if what != NOTIFICATION_SORT_CHILDREN:
		return
	var wide := size.x >= wide_min_width
	var hero_width := floorf(size.x * 0.51)
	var stacked: Array[Control] = []
	var content_height := 0.0
	var weights := 0.0
	for child in get_children():
		if not child is Control:
			continue
		var control := child as Control
		if control.has_meta("wide_only"):
			control.visible = wide
		if control.visible and not (wide and control.name == &"Hero"):
			stacked.append(control)
			content_height += control.get_combined_minimum_size().y
			if control.size_flags_vertical & SIZE_EXPAND:
				weights += control.size_flags_stretch_ratio
	var spare := maxf(0.0, size.y - content_height - (gap * 2 if wide else 0.0))
	var y := gap if wide else 0.0
	if wide:
		fit_child_in_rect(get_node("Hero") as Control, Rect2(0, 0, hero_width, size.y))
	for control in stacked:
		var x := hero_width + gap if wide else 0.0
		var width := size.x - x - (gap if wide else 0.0)
		var height := control.get_combined_minimum_size().y
		if weights > 0.0 and control.size_flags_vertical & SIZE_EXPAND:
			height += floorf(spare * control.size_flags_stretch_ratio / weights)
		fit_child_in_rect(control, Rect2(x, y, width, height))
		y += height
