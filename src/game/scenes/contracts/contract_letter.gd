class_name ContractLetter
extends Control

## The sealed letter on velvet over the window «Контракты дня»: layers that lean with the phone (`TiltLayers`),
## a living candle. The first look of a day breaks the seal; after that it lies broken.

signal ev_seal_broken

@export_group("Nodes")
## Drawn at its design size, scaled as a whole to the room it gets.
@export var picture: Control
@export var seal_left: Control
@export var seal_right: Control
@export var flash: CanvasItem
@export var flame: CanvasItem
@export_group("Seal")
@export var break_delay_sec: float = 0.45
@export var press_sec: float = 0.16
@export var press_scale: float = 0.93
@export var break_sec: float = 0.42
## Where the halves come to rest, design px and degrees.
@export var left_rest: Vector2 = Vector2(-7, 2)
@export var right_rest: Vector2 = Vector2(7, 4)
@export var rest_angle: float = 7.0
@export_group("Candle")
@export var flicker_speed: float = 2.3
@export_range(0.0, 1.0) var flicker: float = 0.22

var _time: float = 0.0
var _tween: Tween


func _ready() -> void:
	resized.connect(_fit)
	_fit()


func _fit() -> void:
	var k := minf(size.x / picture.size.x, size.y / picture.size.y) if picture.size.x > 0.0 else 1.0
	picture.scale = Vector2.ONE * k
	picture.position = Vector2((size.x - picture.size.x * k) * 0.5, (size.y - picture.size.y * k) * 0.5)


func _process(delta: float) -> void:
	if not is_visible_in_tree():
		return
	_time += delta * flicker_speed
	flame.modulate.a = 1.0 - flicker * (0.5 + 0.3 * sin(_time * 2.1) + 0.2 * sin(_time * 5.3 + 1.0))


func show_whole() -> void:
	_rest(0.0)


func show_broken() -> void:
	_rest(1.0)


func break_seal() -> void:
	show_whole()
	if _tween != null:
		_tween.kill()
	_tween = create_tween().set_trans(Tween.TRANS_SINE)
	_tween.tween_interval(break_delay_sec)
	_tween.tween_method(_press, 1.0, press_scale, press_sec)
	_tween.tween_callback(ev_seal_broken.emit)
	_tween.tween_method(_press, press_scale, 1.0, break_sec * 0.3)
	_tween.parallel().tween_method(_rest_at, 0.0, 1.0, break_sec).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_tween.parallel().tween_property(flash, "modulate:a", 0.0, break_sec * 1.6).from(0.9)


func _press(k: float) -> void:
	seal_left.scale = Vector2.ONE * k
	seal_right.scale = Vector2.ONE * k


func _rest(k: float) -> void:
	if _tween != null:
		_tween.kill()
	_press(1.0)
	flash.modulate.a = 0.0
	_rest_at(k)


func _rest_at(k: float) -> void:
	for seal: Control in [seal_left, seal_right]:
		seal.offset_transform_enabled = true
	seal_left.offset_transform_position = left_rest * k
	seal_right.offset_transform_position = right_rest * k
	seal_left.rotation_degrees = -rest_angle * k
	seal_right.rotation_degrees = rest_angle * k
