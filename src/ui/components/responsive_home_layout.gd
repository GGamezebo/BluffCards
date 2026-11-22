@tool
extends Container

## The club illustration and play options share a row on a wide canvas.
## Compact layout uses the authored child order. No duplicate buttons or signals.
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
	var content_height := 0.0
	for child in get_children():
		if child is Control:
			if child.has_meta("wide_only"):
				child.visible = wide
			if child.visible and child.name != &"Hero":
				content_height += child.get_combined_minimum_size().y
	var y := maxf(gap, (size.y - content_height) * 0.5) if wide else 0.0
	for child in get_children():
		if not child is Control or not child.visible:
			continue
		var control := child as Control
		if wide and control.name == &"Hero":
			fit_child_in_rect(control, Rect2(0, 0, hero_width, size.y))
			continue
		var x := hero_width + gap if wide else 0.0
		var width := size.x - x - (gap if wide else 0.0)
		var height := control.get_combined_minimum_size().y
		fit_child_in_rect(control, Rect2(x, y, width, height))
		y += height
