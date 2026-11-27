class_name HomeWindow
extends Control

## Club hall (concept/design «Главная»): the illustrated terrace, two free one-deal tables
## («Быстрая игра» on 4 or 6 seats) and the door to «Турниры». Friends and leaders live in the dock.

signal ev_play(mode: String, seats: int)

@export var quick_cards: Array[TableCard] = []
## First control to focus with keyboard / gamepad.
@export var focus_button: Button
@export var status_label: Label
@export var first_visit_hint: Control


func _ready() -> void:
	for card in quick_cards:
		card.ev_play.connect(func(mode: String, seats: int) -> void: ev_play.emit(mode, seats))


## First prizes of the free tables from the server catalog.
func set_prizes(profile: PlayerProfile) -> void:
	for card in quick_cards:
		var prize := profile.free_prize(card.mode, card.seats)
		card.set_prize("Приз до %s фишек" % Cards.chips(prize) if prize > 0 else "")


func set_status(text: String) -> void:
	status_label.text = text
	status_label.visible = not text.is_empty()


func set_first_visit(first: bool) -> void:
	first_visit_hint.visible = first
