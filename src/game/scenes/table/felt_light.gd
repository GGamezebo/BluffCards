extends TextureRect

## Fade from the current brightness, including when a selection changes mid-transition.
@export var fade_sec: float = 0.28
var target: float = 0.0
var _fade: Tween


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
