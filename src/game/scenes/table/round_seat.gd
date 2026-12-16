extends TableSeat

## Round club seat. The visible count icon anchors both incoming and outgoing cards.
const FeltLight = preload("res://src/game/scenes/table/felt_light.gd")

@export var cards_icon: TextureRect
@export var actor_light: FeltLight
@export var light_span: float = 1.84
@export_range(0.0, 1.0) var light_power: float = 0.53
## Width below which the name uses the compact font.
@export var compact_width: float = 160.0
## Nameplate width relative to the portrait, regular and compact.
@export var plate_widths := Vector2(0.89, 0.96)


func stack_rect() -> Rect2:
	return cards_icon.get_global_rect()


func landing_rect() -> Rect2:
	return stack_rect()



func setup(info: Dictionary, title: String, is_actor: bool, is_target: bool, turn_ratio: float, dense: bool) -> void:
	super.setup(info, title, is_actor, is_target, turn_ratio, dense)
	portrait.get_node("Frame").theme_type_variation = &"NoirActiveFrame" if is_actor else &"NoirRoundFrame"
	actor_light.illuminate(light_power if is_actor else 0.0)
	highlight.theme_type_variation = &"NoirRoundTarget"
	plate.theme_type_variation = &"NoirSeatPlate"
	_fit()


func _fit() -> void:
	super._fit()
	if portrait == null:
		return
	var narrow := size.x < compact_width
	name_label.theme_type_variation = &"NoirNameDense" if narrow else &"NoirSeatCount"
	var head_height := _head_height(size.x)
	var diameter := minf(size.x, head_height)
	plate.custom_minimum_size.x = roundf(diameter * (plate_widths.y if narrow else plate_widths.x))
	var origin := Vector2((size.x - diameter) * 0.5, head_height - diameter)
	for part in [portrait, highlight, turn_glow]:
		part.set_anchors_preset(Control.PRESET_TOP_LEFT)
		part.position = origin
		part.size = Vector2.ONE * diameter
	actor_light.size = Vector2.ONE * diameter * light_span
	actor_light.position = origin + (portrait.size - actor_light.size) * 0.5
	turn_glow.corner_top = diameter * 0.5
	turn_glow.corner_bottom = diameter * 0.5
	minus_badge.set_anchors_preset(Control.PRESET_TOP_LEFT)
	minus_badge.position = origin + Vector2(diameter - minus_badge.size.x, 0.0)
