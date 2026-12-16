extends TextureRect

const CARD_SHADER = preload("res://src/game/scenes/table/card_light.gdshader")
const CARD_POWER := 0.48
const MARGIN := 0.55

## Fade from the current brightness, including when a selection changes mid-transition.
@export var fade_sec: float = 0.28
var target: float = 0.0
var _fade: Tween
var _card_material: ShaderMaterial


func _ready() -> void:
	self_modulate.a = 0.0
	hide()


func illuminate(power: float) -> void:
	if is_equal_approx(target, power):
		return
	target = power
	if _fade != null:
		_fade.kill()
	show()
	_fade = create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_fade.tween_property(self, "self_modulate:a", power, fade_sec)
	if power == 0.0:
		_fade.tween_callback(hide)


## One light per group avoids stacking brightness where cards overlap.
func fit_cards(bounds: Rect2, height: float) -> void:
	if height <= 0.0 or not bounds.has_area():
		return
	if _card_material == null:
		_card_material = ShaderMaterial.new()
		_card_material.shader = CARD_SHADER
		_card_material.set_shader_parameter("margin", MARGIN)
	material = _card_material
	_card_material.set_shader_parameter("half_extent", bounds.size * 0.5 / height)
	var lit := bounds.grow(height * MARGIN)
	size = lit.size
	global_position = lit.position
