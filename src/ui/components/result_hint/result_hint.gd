class_name ResultHint
extends Label

## A few words by the thing just tapped. Outside the scroll container so a hint never changes the height
## of its anchor; a second tap on the same anchor closes it.
var _anchor: Control
var _at: Vector2
var _tip: float
var _below: bool
## The anchor whose hint this press has just closed: its own tap must not open the hint again.
var _dismissed: Control


func present(button: Control) -> void:
	if button == _dismissed:
		_dismissed = null
		return
	get_tree().call_group(&"result_hints", &"hide")
	if not is_in_group(&"result_hints"):
		add_to_group(&"result_hints")
	_anchor = button
	var transform := button.get_global_transform_with_canvas()
	_at = transform.origin
	scale = transform.get_scale()
	var bounds := get_viewport_rect().size / scale
	var center := _at / scale + button.size * 0.5
	var font := get_theme_font("font")
	var natural := 0.0
	for line in atr(text).split("\n"):
		natural = maxf(natural, font.get_string_size(line, HORIZONTAL_ALIGNMENT_LEFT, -1, get_theme_font_size("font_size")).x)
	var width := minf(ceilf(natural) + get_theme_stylebox("normal").get_minimum_size().x + 4, minf(580.0, bounds.x - 40.0))
	autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	update_minimum_size()
	size = Vector2(width, 0)
	update_minimum_size()
	size.y = get_combined_minimum_size().y
	var left := clampf(center.x - width * 0.5, 20, bounds.x - width - 20)
	var top := center.y + button.size.y * 0.5 + 22
	_below = top + size.y <= bounds.y - 16
	if not _below:
		top = center.y - button.size.y * 0.5 - 22 - size.y
	position = Vector2(left, top) * scale
	_tip = clampf(center.x - left, 48, width - 48)
	show()
	queue_redraw()


func _process(_delta: float) -> void:
	if visible and (not is_instance_valid(_anchor) or not _anchor.is_visible_in_tree() or not _at.is_equal_approx(_anchor.get_global_transform_with_canvas().origin)):
		hide()


func _input(event: InputEvent) -> void:
	if not (event is InputEventMouseButton or event is InputEventScreenTouch) or not event.is_pressed():
		return
	if event is InputEventMouseButton and event.device == InputEvent.DEVICE_ID_EMULATION:
		return # The touch it comes from has been here.
	_dismissed = _anchor if visible else null
	hide()


func _draw() -> void:
	var panel := get_theme_stylebox("normal") as StyleBoxFlat
	var edge := 0.0 if _below else size.y
	var direction := -1.0 if _below else 1.0
	var triangle := PackedVector2Array([Vector2(_tip - 18, edge - direction * 2), Vector2(_tip, edge + direction * 18), Vector2(_tip + 18, edge - direction * 2)])
	draw_colored_polygon(triangle, panel.bg_color)
	draw_polyline(triangle, panel.border_color, 3, true)
