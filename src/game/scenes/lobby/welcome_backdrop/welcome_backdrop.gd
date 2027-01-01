class_name WelcomeBackdrop
extends Control

## Everything behind the first-launch welcome: the art with Masha in a band with soft edges, white
## cigarette smoke creeping out of the cards over the whole screen, the brightest white light at the cards.
## Leaning the phone moves the art, the smoke follows a little less (`Tilt`). The owner says where the band
## and the cards are; the smoke is drawn small and stretched, so it is cheap on a phone.

@export var tilt: Tilt
@export_group("Parallax")
## Path of the art at a full lean, design px. The art is larger than its band by this on every side.
@export var art_shift: Vector2 = Vector2(34.0, 20.0)
## The same for the smoke: closer to the viewer, so it moves less.
@export var smoke_shift: Vector2 = Vector2(20.0, 12.0)
@export_group("Smoke")
## Seconds in which the smoke creeps from the cards to the edges of the screen.
@export var spread_sec: float = 5.5
## After a card is opened the smoke calms down to this share of its opacity.
@export_range(0.0, 1.0) var calm_share: float = 0.5
@export var calm_sec: float = 1.1
## One drawn pixel of the smoke covers this many design px.
@export_range(1.0, 8.0) var coarse: float = 4.0
@export_group("Light")
@export var light_delay: float = 0.35
@export var light_sec: float = 1.1
## The light goes out when a card is opened.
@export var light_out_sec: float = 0.6
## The glow of the offer's buttons comes up in this time.
@export var glow_sec: float = 0.7
## Path of that glow at a full lean, design px.
@export var glow_shift: Vector2 = Vector2(38.0, 26.0)
@export_group("Nodes")
@export var band: Control
@export var art: Control
@export var plume: SubViewport
@export var plume_rect: ColorRect
@export var smoke: TextureRect

var _strength: float = 1.0
var _tween: Tween
var _glow: Tween


func _ready() -> void:
	smoke.texture = plume.get_texture()
	_strength = _smoke("strength")
	art.offset_left = -art_shift.x
	art.offset_right = art_shift.x
	art.offset_top = -art_shift.y
	art.offset_bottom = art_shift.y
	resized.connect(_fit)
	visibility_changed.connect(_watch)
	_fit()
	_watch()


func _exit_tree() -> void:
	tilt.watch(self, false)


func _process(_delta: float) -> void:
	art.offset_transform_position = -tilt.lean * art_shift
	_plume().set_shader_parameter("shift", -tilt.lean * smoke_shift)
	_lamp().set_shader_parameter("button_shift", tilt.lean * glow_shift)


## Where the band with the art stands and which cards are lit (global rects).
func place(band_rect: Rect2, cards: Rect2) -> void:
	band.global_position = band_rect.position
	band.size = band_rect.size
	var middle := cards.get_center() - global_position
	_lamp().set_shader_parameter("light_at", middle)
	_lamp().set_shader_parameter("light_half", cards.size * 0.5)
	_plume().set_shader_parameter("source", middle)


## Where the buttons of the offer stand (global rects).
func place_buttons(play_rect: Rect2, skip_rect: Rect2) -> void:
	_lamp().set_shader_parameter("play_at", play_rect.get_center() - global_position)
	_lamp().set_shader_parameter("play_half", play_rect.size * 0.5)
	_lamp().set_shader_parameter("skip_at", skip_rect.get_center() - global_position)
	_lamp().set_shader_parameter("skip_half", skip_rect.size * 0.5)


## The offer is here: its buttons light the smoke around them.
func glow() -> void:
	if _glow != null:
		_glow.kill()
	_glow = create_tween()
	_glow.tween_method(_set_glow, 0.0, 1.0, glow_sec).set_trans(Tween.TRANS_SINE)


func button_light() -> float:
	return _smoke("buttons")


## The smoke starts to creep and the light at the cards comes up.
func play() -> void:
	_restart()
	_set_smoke(1.0)
	_tween.tween_method(_set_spread, 0.0, 1.0, spread_sec)
	_tween.tween_method(_set_light, 0.0, 1.0, light_sec).set_delay(light_delay).set_trans(Tween.TRANS_SINE)
	_set_light(0.0)


## A card is opened: the light goes out, the smoke thins and stays quiet behind the offer.
func calm() -> void:
	_restart()
	_tween.tween_method(_set_spread, _plume().get_shader_parameter("spread"), 1.0, calm_sec)
	_tween.tween_method(_set_light, _smoke("light"), 0.0, light_out_sec).set_trans(Tween.TRANS_SINE)
	_tween.tween_method(_set_smoke, 1.0, calm_share, calm_sec).set_trans(Tween.TRANS_SINE)


func light() -> float:
	return _smoke("light")


func _restart() -> void:
	if _tween != null:
		_tween.kill()
	_tween = create_tween().set_parallel()


func _fit() -> void:
	plume.size = Vector2i((size / coarse).ceil().max(Vector2.ONE * 2.0))
	plume_rect.size = plume.size
	_plume().set_shader_parameter("area", size)
	_lamp().set_shader_parameter("area", size)


func _watch() -> void:
	tilt.watch(self, is_visible_in_tree())
	set_process(is_visible_in_tree())


func _plume() -> ShaderMaterial:
	return plume_rect.material as ShaderMaterial


func _lamp() -> ShaderMaterial:
	return smoke.material as ShaderMaterial


func _smoke(parameter: String) -> float:
	return float(_lamp().get_shader_parameter(parameter))


func _set_spread(value: float) -> void:
	_plume().set_shader_parameter("spread", value)


func _set_light(value: float) -> void:
	_lamp().set_shader_parameter("light", value)


func _set_glow(value: float) -> void:
	_lamp().set_shader_parameter("buttons", value)


func _set_smoke(share: float) -> void:
	_lamp().set_shader_parameter("strength", _strength * share)
