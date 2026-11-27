@tool
class_name TableCard
extends PanelContainer

## Lobby card of one free public table: «4 игрока», the first prize and «Играть →» — a smaller
## copy of the club's poster card. The window passes the prize text from the server catalog.

signal ev_play(mode: String, seats: int)

## Table format sent to the server: "quick" (one deal) | "series" (to one winner).
@export_enum("quick", "series") var mode: String = "quick"
## Seats of the table sent to the server.
@export var seats: int = 4
@export var title: String = "4 игрока":
	set(value):
		title = value
		if title_label != null:
			title_label.text = value
@export var title_label: Label
@export var prize_label: Label
@export var play_button: Button


func _ready() -> void:
	title = title
	if not Engine.is_editor_hint():
		play_button.pressed.connect(func() -> void: ev_play.emit(mode, seats))


## Prize line under the title ("" hides it).
func set_prize(text: String) -> void:
	prize_label.text = text
	prize_label.visible = not text.is_empty()
