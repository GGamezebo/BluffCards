class_name HomeWindow
extends Control

## Club hall (concept/design/noir-club «Главная»): the hero art, two free one-deal poster tables
## («Одна партия» on 4 or 6 seats) and the door to «Турниры». Friends and leaders live in the dock.
## A first-time guest sees `intro` (`FirstIntro`) over the hero art instead of the tagline.

signal ev_play(mode: String, seats: int)
## The first acquaintance (intro) or the account's «Повторить» starts the staged mission.
signal ev_lesson

@export var quick_cards: Array[TableCard] = []
@export var status_label: Label
## The first-visit block shown to a new guest (the intro over the hero art).
@export var first_visit_hint: Control
## Button of the old first-visit strip, kept (the strip itself stays hidden); still emits `ev_lesson`.
@export var lesson_button: Button
@export var intro: FirstIntro
@export var hero: Control
@export var tagline: Control
## The hero gets this height for a first-time guest, so the block never covers the lady's eyes.
@export var first_hero_height: float = 372.0

var _base_hero_height: float = 0.0


func _ready() -> void:
	_base_hero_height = hero.custom_minimum_size.y
	lesson_button.pressed.connect(func() -> void: ev_lesson.emit())
	intro.ev_lesson.connect(func() -> void: ev_lesson.emit())
	for card in quick_cards:
		card.ev_play.connect(func(mode: String, seats: int) -> void: ev_play.emit(mode, seats))


## First prizes of the free tables from the server catalog.
func set_prizes(profile: PlayerProfile) -> void:
	for card in quick_cards:
		var prize := profile.free_prize(card.mode, card.seats)
		card.set_prize(Cards.chips(prize) if prize > 0 else "")


func set_status(text: String) -> void:
	status_label.text = text
	status_label.visible = not text.is_empty()


## Only toggles what is shown: called on every profile update, it never resets the intro.
func set_first_visit(first: bool) -> void:
	first_visit_hint.visible = first
	tagline.visible = not first
	var art := hero.get_node("Art") as TextureRect
	art.anchor_left = -0.30 if first else 0.0
	art.anchor_right = 0.70 if first else 1.0
	hero.custom_minimum_size.y = first_hero_height if first else _base_hero_height
