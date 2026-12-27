class_name XpBar
extends Control

## Turquoise bar of the player's experience: the same on the result and in the account. While somebody
## moves `share`, `heat` lights a spark at its edge; `flash()` = the bar has just been filled.

@export_group("Nodes")
@export var bar: ProgressBar
@export var spark: Control
@export var light: CanvasItem
@export_group("Feel")
@export var flash_sec: float = 0.45

## Filled part, 0..1.
var share: float = 0.0:
	set(value):
		share = clampf(value, 0.0, 1.0)
		_place()
## Brightness of the spark, 0..1.
var heat: float = 0.0:
	set(value):
		heat = value
		spark.modulate.a = value
var _tween: Tween


func _ready() -> void:
	resized.connect(_place)
	heat = 0.0
	light.modulate.a = 0.0
	_place()


## `need` 0 = the last level: the bar stays full.
func setup(have: int, need: int) -> void:
	share = 1.0 if need <= 0 else float(have) / need


## No spark and no flash.
func rest() -> void:
	if _tween != null:
		_tween.kill()
		_tween = null
	heat = 0.0
	light.modulate.a = 0.0


func flash() -> void:
	if _tween != null:
		_tween.kill()
	_tween = create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	_tween.tween_property(light, "modulate:a", 0.0, flash_sec).from(1.0)


func _place() -> void:
	bar.value = share
	spark.position = Vector2(size.x * share, size.y * 0.5) - spark.size * 0.5
