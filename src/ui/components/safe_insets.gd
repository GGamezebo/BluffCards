extends MarginContainer

## Keeps the content clear of a phone's cut-outs and system bars. The margin may live inside a
## centred stage, so only the part of the safe area that overlaps this margin on screen counts.
## That overlap is measured again whenever the margin moves or resizes: in `_ready` the containers
## have not laid it out yet, and insets taken from that rect push the column off screen.

@export var edge_padding := 24
@export var side_padding := 10
## Safe area to try on desktop, in canvas units; empty = the device's own (desktop has none).
@export var preview_safe_area := Rect2()

var _queued := false


func _ready() -> void:
	set_notify_transform(true)
	get_viewport().size_changed.connect(_queue_update)
	_queue_update()


func _notification(what: int) -> void:
	if what == NOTIFICATION_RESIZED or what == NOTIFICATION_TRANSFORM_CHANGED:
		_queue_update()


## One measurement per batch of layout changes, after the containers have placed this margin.
func _queue_update() -> void:
	if _queued or not is_inside_tree():
		return
	_queued = true
	_update_insets.call_deferred()


## The safe area in canvas units; empty when there is nothing to keep clear of.
func _safe_area() -> Rect2:
	if preview_safe_area.has_area():
		return preview_safe_area
	if not OS.has_feature("mobile"):
		return Rect2()
	var safe := DisplayServer.get_display_safe_area()
	if not safe.has_area():
		return Rect2()
	var window := DisplayServer.window_get_size()
	var ratio := get_viewport_rect().size / Vector2(maxi(1, window.x), maxi(1, window.y))
	return Rect2(Vector2(safe.position) * ratio, Vector2(safe.size) * ratio)


func _update_insets() -> void:
	_queued = false
	if not is_inside_tree():
		return
	var top := edge_padding
	var bottom := edge_padding
	var left := side_padding
	var right := side_padding
	var safe := _safe_area()
	if safe.has_area():
		# Only the on-screen part counts: when the insets make the column wider than the screen,
		# it spills past both edges, and measuring that spill would grow the insets without end.
		var screen := Rect2(Vector2.ZERO, get_viewport_rect().size)
		var rect := get_global_rect().intersection(screen)
		top = maxi(top, ceili(safe.position.y))
		bottom = maxi(bottom, ceili(screen.size.y - safe.end.y))
		left = maxi(left, ceili(safe.position.x - rect.position.x))
		right = maxi(right, ceili(rect.end.x - safe.end.x))
	_set_margin("margin_top", top)
	_set_margin("margin_bottom", bottom)
	_set_margin("margin_left", left)
	_set_margin("margin_right", right)


## Only real changes: a new margin re-lays out the column, which measures it again.
func _set_margin(margin: StringName, value: int) -> void:
	if not has_theme_constant_override(margin) or get_theme_constant(margin) != value:
		add_theme_constant_override(margin, value)
