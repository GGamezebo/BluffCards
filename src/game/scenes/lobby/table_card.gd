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
## Poster art and table tone (noir club card); the scene's own art and tone when unset / clear.
@export var art: Texture2D:
	set(value):
		art = value
		_paint()
@export var tone: Color = Color.TRANSPARENT:
	set(value):
		tone = value
		_paint()
## Poster TextureRect that shows `art`.
@export var art_rect: TextureRect
## Parts drawn white and tinted with `tone` (card fill, fades over the art).
@export var tinted: Array[CanvasItem] = []
@export var title_label: Label
@export var prize_label: Label
## Shown and hidden with the prize (caption, chip icon around the value); null = the label alone.
@export var prize_row: Control
@export var play_button: Button


func _ready() -> void:
	title = title
	_paint()
	if not Engine.is_editor_hint():
		play_button.pressed.connect(func() -> void: ev_play.emit(mode, seats))


## Prize line under the title ("" hides it).
func set_prize(text: String) -> void:
	prize_label.text = text
	(prize_row if prize_row != null else prize_label).visible = not text.is_empty()


func _paint() -> void:
	if art != null and art_rect != null:
		art_rect.texture = art
	if tone.a > 0.0:
		for part in tinted:
			if part != null:
				part.self_modulate = tone
