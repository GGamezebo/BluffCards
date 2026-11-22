extends MarginContainer

@export var edge_padding := 24

func _ready() -> void:
	get_viewport().size_changed.connect(_update_insets)
	_update_insets()

func _update_insets() -> void:
	var top := edge_padding
	var bottom := edge_padding
	var left := 10
	var right := 10
	if OS.has_feature("mobile"):
		var safe := DisplayServer.get_display_safe_area()
		var window_size := DisplayServer.window_get_size()
		var canvas := get_viewport_rect().size
		var ratio := canvas / Vector2(maxi(1, window_size.x), maxi(1, window_size.y))
		if safe.has_area():
			top = maxi(top, ceili(safe.position.y * ratio.y))
			bottom = maxi(bottom, ceili((window_size.y - safe.end.y) * ratio.y))
			# This margin can live inside a centered stage. Only apply the portion
			# of the physical safe area that actually intersects that stage.
			left = maxi(left, ceili(safe.position.x * ratio.x - global_position.x))
			right = maxi(right, ceili(global_position.x + size.x - safe.end.x * ratio.x))
	add_theme_constant_override("margin_top", top)
	add_theme_constant_override("margin_bottom", bottom)
	add_theme_constant_override("margin_left", left)
	add_theme_constant_override("margin_right", right)
