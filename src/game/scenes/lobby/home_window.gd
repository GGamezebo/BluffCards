class_name HomeWindow
extends Control

## Club hall (concept/design/noir-club «Главная»): the hero art, two free one-deal poster tables
## («Одна партия» on 4 or 6 seats) and the door to «Турниры». Friends and leaders live in the dock.
## A first-time guest sees `intro` (`FirstIntro`) over the hero art instead of the tagline. The hero art is
## layers that lean with the phone (`TiltLayers`).

signal ev_play(mode: String, seats: int)
## The first acquaintance (intro) or the account's «Повторить» starts the first mission.
signal ev_lesson
## The plaque: "contracts" or what its news tells of ("games").
signal ev_open_club_gift
signal ev_plaque(target: String)

@export var quick_cards: Array[TableCard] = []
@export var status_label: Label
## The first-visit block shown to a new guest (the intro over the hero art).
@export var first_visit_hint: Control
## Button of the old first-visit strip, kept (the strip itself stays hidden); still emits `ev_lesson`.
@export var lesson_button: Button
@export var intro: FirstIntro
@export var hero: Control
@export var tagline: Control
## «Контракты дня» and the news of the menu, over the tables; comes with the end of the lesson.
@export var gift_button: Button
@export var gift: ClubGift
@export var contracts_row: ContractsRow
@export var plaque: Control
@export var scroll: ScrollContainer
## «Играть» of the contracts window: the two free tables swell in turn, this much and for this long.
@export var point_scale: float = 1.05
@export var point_sec: float = 0.5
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
var _glinted_day := ""
var _newcomer: bool = false
var _lesson_done: bool = false
var _pointing: Tween


func _ready() -> void:
	_base_hero_height = hero.custom_minimum_size.y
	lesson_button.pressed.connect(func() -> void: ev_lesson.emit())
	intro.ev_lesson.connect(func() -> void: ev_lesson.emit())
	gift_button.pressed.connect(ev_open_club_gift.emit)
	gift.changed.connect(_show_foot)
	contracts_row.ev_open.connect(ev_plaque.emit)
	contracts_row.contracts.changed.connect(_show_foot)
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
	_newcomer = first
	_show_foot()
	men.visible = not first
	var middle := 0.5 - masha_aside if first else 0.5
	var half := masha_room * 0.5 if first else 0.5
	masha.anchor_left = middle - half
	masha.anchor_right = middle + half
	masha.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED if first else TextureRect.STRETCH_KEEP_ASPECT_COVERED
	hero.custom_minimum_size.y = first_hero_height if first else _base_hero_height


func _exit_tree() -> void:
	gift.changed.disconnect(_show_foot)
	contracts_row.contracts.changed.disconnect(_show_foot)


## «Контракты дня» come into the menu when the lesson with Masha is over (the server counts them always).
func set_lesson_done(done: bool) -> void:
	_lesson_done = done
	_show_foot()


## The plaque and the gift keep their places while the server has not answered yet: nothing around may jump.
func _show_foot() -> void:
	gift_button.visible = not gift.off
	contracts_row.set_compact(gift_button.visible)
	gift_button.get_node("Check").visible = gift.claimed
	contracts_row.visible = contracts_row.contracts.state != DailyContracts.State.OFF
	plaque.visible = _lesson_done and not _newcomer and (gift_button.visible or contracts_row.visible)
	tagline.visible = not _newcomer
	if plaque.visible and gift.state == ClubGift.State.READY and gift.day != _glinted_day:
		_glinted_day = gift.day
		var glint := create_tween()
		var box := gift_button.get_node("Box")
		glint.tween_property(box, "modulate", Color(1.6, 1.5, 1.25), 0.24)
		glint.tween_property(box, "modulate", Color.WHITE, 0.36)


## Here are the tables: the choice between 4 and 6 stays with the player.
func point_at_tables() -> void:
	if quick_cards.is_empty() or not is_inside_tree():
		return
	await get_tree().process_frame # the layout of a window that was hidden
	scroll.ensure_control_visible(quick_cards[0])
	if _pointing != null:
		_pointing.kill()
	_pointing = create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	for card in quick_cards:
		card.pivot_offset = card.size * 0.5
		_pointing.tween_property(card, "scale", Vector2.ONE * point_scale, point_sec * 0.4)
		_pointing.parallel().tween_property(card, "modulate", Color(1.25, 1.2, 1.1), point_sec * 0.4)
		_pointing.tween_property(card, "scale", Vector2.ONE, point_sec * 0.6)
		_pointing.parallel().tween_property(card, "modulate", Color.WHITE, point_sec * 0.6)
