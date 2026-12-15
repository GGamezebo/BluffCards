extends TableSeat

## Isolated visual experiment. The production table keeps its original seat scene.
func setup(info: Dictionary, title: String, is_actor: bool, is_target: bool, turn_ratio: float, dense: bool) -> void:
	super.setup(info, title, is_actor, is_target, turn_ratio, dense)
	plate.theme_type_variation = &"PreviewNamePlate"
	highlight.theme_type_variation = &"PreviewRoundTarget"
	name_label.theme_type_variation = &"PreviewNameDense" if dense else &"NoirSeatName"
	_fit()


func _fit() -> void:
	super._fit()
	if portrait == null:
		return
	var head_height := _head_height(size.x)
	var diameter := minf(size.x, head_height)
	var origin := Vector2((size.x - diameter) * 0.5, head_height - diameter)
	for part in [portrait, highlight, turn_glow]:
		part.set_anchors_preset(Control.PRESET_TOP_LEFT)
		part.position = origin
		part.size = Vector2.ONE * diameter
	turn_glow.corner_top = diameter * 0.5
	turn_glow.corner_bottom = diameter * 0.5
	minus_badge.set_anchors_preset(Control.PRESET_TOP_LEFT)
	minus_badge.position = origin + Vector2(diameter - minus_badge.size.x, 0.0)
