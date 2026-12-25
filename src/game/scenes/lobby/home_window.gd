class_name HomeWindow
extends Control

## Club hall (concept/design/noir-club «Главная»): the hero art, two free one-deal poster tables
## («Одна партия» on 4 or 6 seats) and the door to «Турниры». Friends and leaders live in the dock.
## A first-time guest sees `intro` (`FirstIntro`) over the hero art instead of the tagline. The hero art is
## layers that lean with the phone (`TiltLayers`).

signal ev_play(mode: String, seats: int)
## The first acquaintance (intro) or the account's «Повторить» starts the first mission.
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
## Masha and the men behind her: layers of the hero art, before the night city.
@export var masha: TextureRect
@export var men: Control
## A first-time guest sees Masha alone, moved to the left by this share of the width: the block stands beside.
@export_range(0.0, 0.5) var masha_aside: float = 0.30
## Her layer is this many windows wide then: wider than her picture at any height, so her hair and shoulder
## are not cut off beside the block.
@export var masha_room: float = 6.0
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
	men.visible = not first
	var middle := 0.5 - masha_aside if first else 0.5
	var half := masha_room * 0.5 if first else 0.5
	masha.anchor_left = middle - half
	masha.anchor_right = middle + half
	masha.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED if first else TextureRect.STRETCH_KEEP_ASPECT_COVERED
	hero.custom_minimum_size.y = first_hero_height if first else _base_hero_height
