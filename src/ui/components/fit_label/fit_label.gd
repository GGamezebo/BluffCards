class_name FitLabel
extends Label

## One line that never runs out of the width its parent gives it: a longer word (another language) gets
## smaller letters. The size of the theme stays wherever the text fits.

## Never smaller than this share of the theme's size.
@export_range(0.3, 1.0, 0.05) var least: float = 0.6

## Changing the letters resizes the label, which asks to fit again.
var _fitting := false


func _ready() -> void:
	clip_text = true
	resized.connect(_fit)
	_fit()


func _notification(what: int) -> void:
	if what == NOTIFICATION_TRANSLATION_CHANGED and is_node_ready():
		_fit()


func _fit() -> void:
	if _fitting:
		return
	_fitting = true
	remove_theme_font_size_override(&"font_size")
	var full := get_theme_font_size(&"font_size")
	var wide := get_theme_font(&"font").get_string_size(atr(text), HORIZONTAL_ALIGNMENT_LEFT, -1, full).x
	if size.x > 0.0 and wide > size.x:
		add_theme_font_size_override(&"font_size", maxi(int(full * least), floori(full * size.x / wide)))
	_fitting = false
