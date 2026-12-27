class_name LevelBadge
extends Control

## Octagon with the player's level on their portrait of the result. `pop()` = the level has just grown.

@export_group("Nodes")
@export var plate: Control
@export var number: Label
@export var glow: CanvasItem
@export_group("Feel")
@export var pop_scale: float = 1.32
@export var pop_sec: float = 0.5
@export var glow_sec: float = 0.9

var level: int = 0:
	set(value):
		level = value
		number.text = str(value)
		number.theme_type_variation = &"NoirLevelEmblem" if value < 100 else &"NoirLevelEmblemLong"
var _tween: Tween


## Stops the show of a new level.
func rest() -> void:
	if _tween != null:
		_tween.kill()
		_tween = null
	plate.scale = Vector2.ONE
	glow.modulate.a = 0.0


func pop(to: int) -> void:
	level = to
	rest()
	plate.pivot_offset = plate.size * 0.5
	_tween = create_tween().set_parallel()
	_tween.tween_property(plate, "scale", Vector2.ONE, pop_sec).from(Vector2.ONE * pop_scale).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_tween.tween_property(glow, "modulate:a", 0.0, glow_sec).from(1.0).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
