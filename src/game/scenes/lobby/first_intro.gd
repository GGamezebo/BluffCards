class_name FirstIntro
extends Control

## The spotlight asks for all three cards. The inline banner still allows a single flip.

signal ev_lesson
signal ev_revealed
## Spotlight: a new card was tapped; how many are still shut.
signal ev_progress(remaining: int)

@export var spotlight: bool = false

const FeltLight = preload("res://src/game/scenes/table/felt_light.gd")
@onready var _light: FeltLight = $Content/Fan/Glow

## Fixed faces behind the three cards (card = rank * 4 + suit): 7♣, 9♠, Д♥. Never a king, always different.
const REVEALED_CARDS: Array[int] = [20, 31, 42]

## Rank printed on the shut cards (К).
@export_range(0, 12) var claim_rank: int = 11
@export var flip_sec: float = 0.44
## A start that did not leave the lobby (no server) can be pressed again after this.
@export var unlock_sec: float = 4.0
@export_group("Nodes")
@export var fan: Control
@export var backs: Array[CardBack] = []
@export var faces: Array[CardFace] = []
@export var action_button: Button
@export_group("Texts")
## Masha's invitation while the cards are shut (two short lines).
@export var invite_caption: String = "Я Маша.\nУчу играть!"
@export var bluff_caption: String = "Блеф! Стопка моя."
## Spotlight prompt before the first tap.
@export var prompt_all: String = "Открой все три карты"
## Spotlight prompt with one card left.
@export var remaining_one: String = "Осталась 1 карта"
## Spotlight prompt with several cards left (%d = count).
@export var remaining_many: String = "Осталось %d карты"
## The button right under the cards: starts the lesson at once.
@export var lesson_action: String = "Обучение"
## The same button after a card was opened.
@export var cards_action: String = "Начать урок"

## Index of the opened card, -1 while none.
var picked: int = -1
var revealed: bool = false
var _started: bool = false
## Spotlight: indices of the cards already tapped, and how many finished turning.
var _tapped: Dictionary = {}
var _flipped: int = 0


func _ready() -> void:
	for i in backs.size():
		backs[i].setup(i, true, false, claim_rank)
		backs[i].ev_picked.connect(_on_pick)
		faces[i].card = REVEALED_CARDS[i]
		faces[i].visible = false
		faces[i].mouse_filter = Control.MOUSE_FILTER_IGNORE
	action_button.pressed.connect(_on_action)
	fan.resized.connect(_fit_light)
	_fit_light()
	_light.illuminate(FeltLight.LESSON_CARD_POWER)
	_refresh()


func _fit_light() -> void:
	var left := backs.front().get_parent() as Control
	var right := backs.back().get_parent() as Control
	var bounds := left.get_rect().merge(right.get_rect())
	bounds.position += fan.global_position
	_light.fit_cards(bounds, left.size.y)


func _refresh() -> void:
	$Content/Replica.text = bluff_caption.replace("! ", "!\n") if revealed else invite_caption
	action_button.visible = not spotlight
	action_button.text = cards_action if revealed else lesson_action
	# Not while a card is turning over: the lesson starts either at once or after the flip.
	action_button.disabled = _started or (picked >= 0 and not revealed)


func _on_pick(index: int) -> void:
	if _started:
		return
	if spotlight:
		# Every distinct card turns on its own, in any order and at any speed; repeats are ignored.
		if _tapped.has(index):
			return
		_tapped[index] = true
		picked = index if picked < 0 else picked
		if _tapped.size() == backs.size():
			_light.illuminate(0.0)
		backs[index].disabled = true
		backs[index].mouse_default_cursor_shape = Control.CURSOR_ARROW
		ev_progress.emit(backs.size() - _tapped.size())
		_flip_card(index, _on_spot_flipped)
		return
	if picked >= 0:
		return
	picked = index
	_refresh()
	_light.illuminate(0.0)
	for back in backs:
		back.disabled = true
		back.mouse_default_cursor_shape = Control.CURSOR_ARROW
	_flip_card(index, _on_revealed)


func _flip_card(index: int, done: Callable) -> void:
	var back := backs[index]
	var face := faces[index]
	back.position = (back.scale - Vector2.ONE) * back.size * 0.5
	back.pivot_offset = back.size * 0.5
	face.pivot_offset = face.size * 0.5
	var flip := create_tween()
	flip.tween_property(back, "scale:x", 0.0, flip_sec * 0.5).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
	flip.tween_callback(func() -> void:
		back.visible = false
		face.scale.x = 0.0
		face.visible = true
	)
	flip.tween_property(face, "scale:x", 1.0, flip_sec * 0.5).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	flip.tween_callback(done)


## The spotlight is done only when the last of the three cards has finished turning.
func _on_spot_flipped() -> void:
	_flipped += 1
	if _flipped >= backs.size():
		_on_revealed()


## «Открой все три карты», then how many are left (0 → empty).
func remaining_text(remaining: int) -> String:
	if remaining >= backs.size():
		return prompt_all
	if remaining <= 0:
		return ""
	if remaining == 1:
		return remaining_one
	return remaining_many % remaining


func _on_revealed() -> void:
	revealed = true
	_refresh()
	ev_revealed.emit()


func _on_action() -> void:
	if _started or (picked >= 0 and not revealed):
		return
	_started = true
	_refresh()
	ev_lesson.emit()
	get_tree().create_timer(unlock_sec).timeout.connect(_unlock)


func _unlock() -> void:
	_started = false
	_refresh()
