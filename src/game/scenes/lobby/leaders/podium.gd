class_name Podium
extends Control

## Illustrated card with the first three places. Each board has its own scene (teal with laurels,
## claret with framed portraits, navy with chip stacks); the script only fills the places.

## Everything drawn; keeps its design height and is scaled as a whole.
@export var card: Control
@export var design_height: float = 380.0
## First, second, third.
@export var places: Array[PodiumPlace] = []

## 1 = design size, less in low windows.
var card_scale: float = 1.0:
	set(value):
		card_scale = value
		custom_minimum_size.y = design_height * value
		_fit()


func _ready() -> void:
	resized.connect(_fit)
	_fit()


func _fit() -> void:
	card.scale = Vector2.ONE * card_scale
	card.size = Vector2(size.x / card_scale, design_height)


func setup(rows: Array, style: LeaderboardStyle) -> void:
	for i in places.size():
		places[i].visible = i < rows.size()
		if i < rows.size():
			places[i].setup(rows[i], style)
