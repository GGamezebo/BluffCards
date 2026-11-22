@tool
extends Control

@export var shuffling := false
@export var card_texture: Texture2D = preload("res://assets/art/cards/card_back.svg")
var _time := 0.0

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE

func _process(delta: float) -> void:
	if shuffling:
		_time += delta
		queue_redraw()

func _draw() -> void:
	var height := minf(size.y * 0.78, size.x * 0.85)
	var card_size := Vector2(height * 0.7, height)
	for i in 4:
		var spread := sin(_time * 2.4 + i * 0.7) * height * 0.23 if shuffling else float(i - 2) * 3.0
		var center := size * 0.5 + Vector2(spread, float(i - 2) * -3.0)
		draw_set_transform(center, sin(_time * 2.4 + i) * 0.12 if shuffling else -0.08)
		draw_texture_rect(card_texture, Rect2(-card_size * 0.5, card_size), false)
	draw_set_transform(Vector2.ZERO)
