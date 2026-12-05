@tool
extends PanelContainer

@export var count: int = 0:
	set(value):
		count = maxi(0, value)
		_refresh()
@export var compact: bool = true:
	set(value):
		compact = value
		_refresh()
@export var neutral_style: StyleBox
@export var active_style: StyleBox

func _ready() -> void:
	_refresh()

func _refresh() -> void:
	if not is_node_ready():
		return
	var color := Color("#ffc6ad") if count > 0 else Color("#9caec8")
	add_theme_stylebox_override("panel", active_style if count > 0 else neutral_style)
	$Row/Icon.self_modulate = color
	$Row/Count.add_theme_color_override("font_color", color)
	$Row/Count.text = str(count) if compact else "Минусы: %d" % count
	tooltip_text = "Минусы: %d. Каждый минус — собранная четвёрка. Чем меньше, тем лучше." % count
