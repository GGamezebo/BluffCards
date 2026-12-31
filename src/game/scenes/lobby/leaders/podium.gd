class_name Podium
extends Control

## Fixed composition centered in the available column.
## Everything drawn; keeps its design height and is scaled as a whole.
@export var card: Control
@export var design_height: float = 410.0
## First, second, third.
@export var places: Array[PodiumPlace] = []

## 1 = design size, less in low windows.
var card_scale: float = 1.0:
	set(value):
		card_scale = value
		_fit()


func _ready() -> void:
	resized.connect(_fit)
	_fit()


func _fit() -> void:
	var zoom := minf(card_scale, size.x / card.size.x)
	card.scale = Vector2.ONE * zoom
	card.position = Vector2((size.x - card.size.x * zoom) * 0.5, 0.0)
	custom_minimum_size.y = design_height * zoom


func setup(rows: Array, style: LeaderboardStyle) -> void:
	$Card/Light.self_modulate = style.light
	for i in places.size():
		places[i].visible = i < rows.size()
		if i < rows.size():
			places[i].setup(rows[i], style)
