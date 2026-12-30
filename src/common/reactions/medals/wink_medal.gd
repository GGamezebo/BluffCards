class_name WinkMedal
extends Control

## The emotion «Подмигивание»: a black and gold medal that looks at you with both eyes, tilts its face and winks, a
## glint runs over the gold. At rest it holds the wink (chips, lists). Everything is laid out in `wink_medal.tscn`.

@export_group("Nodes")
@export var face: Control
@export var eye_open: Control
@export var eye_shut: Control
## The rim and the features: the glint of its material (`shine.gdshader`) runs along them.
@export var glint: CanvasItem
@export_group("Feel")
## The look before the wink.
@export var look_sec: float = 0.34
## The lid falls and rises.
@export var lid_sec: float = 0.09
@export var hold_sec: float = 0.42
## The eye opens for this long before the second, lasting wink.
@export var between_sec: float = 0.16
@export var tilt_deg: float = 9.0
@export var glint_sec: float = 0.6

var _tween: Tween


func _ready() -> void:
	resized.connect(_pivot)
	_pivot()
	rest()


## Both eyes, a wink, a short look and the wink that stays.
func play() -> void:
	_stop()
	_lid(0.0)
	_glint(0.0)
	face.rotation = 0.0
	_tween = create_tween()
	_tween.tween_interval(look_sec)
	_wink(1.0)
	_tween.parallel().tween_property(face, "rotation", deg_to_rad(tilt_deg), lid_sec * 2.0).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_tween.parallel().tween_method(_glint, 0.0, 1.0, glint_sec).set_trans(Tween.TRANS_SINE)
	_tween.tween_interval(maxf(0.0, hold_sec - glint_sec + lid_sec))
	_wink(0.0)
	_tween.tween_interval(between_sec)
	_wink(1.0)
	_tween.tween_property(face, "rotation", 0.0, 0.3).set_trans(Tween.TRANS_SINE)


## The still picture: the eye is shut, nothing moves.
func rest() -> void:
	_stop()
	face.rotation = 0.0
	_lid(1.0)
	_glint(0.0)


func _wink(shut: float) -> void:
	_tween.tween_method(_lid, 1.0 - shut, shut, lid_sec).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)


## 0 = the eye is open, 1 = shut.
func _lid(shut: float) -> void:
	eye_open.scale.y = maxf(0.05, 1.0 - shut)
	eye_open.modulate.a = 1.0 - smoothstep(0.55, 1.0, shut)
	eye_shut.modulate.a = smoothstep(0.45, 0.9, shut)


func _glint(way: float) -> void:
	(glint.material as ShaderMaterial).set_shader_parameter("way", way)


func _pivot() -> void:
	face.pivot_offset = size * 0.5
	# The eye closes about its own middle.
	eye_open.pivot_offset = Vector2(size.x * 0.68, size.y * 0.48)


func _stop() -> void:
	if _tween != null:
		_tween.kill()
		_tween = null
