@tool
class_name PileView
extends Control

## Older packets only; the current packet is displayed separately above this pile.
@export var card_count: int = 0:
	set(value):
		card_count = maxi(0, value)
		queue_redraw()
@export var card_size := Vector2(120, 172)
@export var max_depth: float = 28.0
@export var texture: Texture2D = preload("res://assets/art/cards/card_back.svg")

func _ready() -> void:
	resized.connect(queue_redraw)

func _depth(count: int) -> float:
	return minf(max_depth, sqrt(maxf(0, count - 1)) * 4.5)

func top_center_global() -> Vector2:
	return global_position + Vector2(size.x * 0.5, card_size.x * 0.5)


## The top card as an upright rect; on the felt it lies turned by PI / 2.
func top_rect_global() -> Rect2:
	return Rect2(top_center_global() - card_size * 0.5, card_size)

func _draw() -> void:
	if card_count <= 0 or texture == null:
		return
	var layers := mini(card_count, 12)
	var depth := _depth(card_count)
	for i in layers:
		var weight := float(i) / maxf(1, layers - 1)
		# Small offsets expose the cream edges without sprawling over the controls.
		var x := sin(weight * PI * 3.0) * 3.0
		var center := Vector2(size.x * 0.5 + x, card_size.x * 0.5 + (1.0 - weight) * depth)
		draw_set_transform(center + Vector2(2, 3), PI * 0.5)
		draw_texture_rect(texture, Rect2(-card_size * 0.5, card_size), false, Color(0.02, 0.03, 0.07, 0.35))
		draw_set_transform(center, PI * 0.5)
		draw_texture_rect(texture, Rect2(-card_size * 0.5, card_size), false)
	draw_set_transform(Vector2.ZERO)
