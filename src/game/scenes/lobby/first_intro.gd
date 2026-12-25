class_name FirstIntro
extends Control

signal ev_lesson
signal ev_revealed
## A card was tapped (the flip starts).
signal ev_picked

## The welcome over the lobby: captions in comic boxes, cards in smoke, no button of its own (off = the
## inline block of the home window: a plain line, white light, the lesson button).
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
## Masha's line of the inline block.
@export var replica: Label
## Masha's line in a comic box (spotlight only).
@export var balloon: ComicBox
@export var balloon_line: Label
## Smoke behind the cards (spotlight only), shader `first_intro_smoke.gdshader`.
@export var smoke: ColorRect
@export_group("Spotlight")
## How far (design units) the shorter verdict moves left, back towards Masha.
@export var verdict_shift: float = 36.0
## How long the smoke takes to dissipate after the first tap.
@export var smoke_fade_sec: float = 0.8
@export_group("Texts")
## Masha's invitation while the cards are shut (two short lines).
@export var invite_caption: String = "Я Маша.\nУчу играть!"
@export var bluff_caption: String = "Блеф! Стопка моя."
## The button right under the cards: starts the lesson at once.
@export var lesson_action: String = "Обучение"
## The same button after a card was opened.
@export var cards_action: String = "Начать урок"

## Index of the opened card, -1 while none.
var picked: int = -1
var revealed: bool = false
var _started: bool = false


func _ready() -> void:
	for i in backs.size():
		backs[i].setup(i, true, false, claim_rank)
		backs[i].ev_picked.connect(_on_pick)
		faces[i].card = REVEALED_CARDS[i]
		faces[i].visible = false
		faces[i].mouse_filter = Control.MOUSE_FILTER_IGNORE
	action_button.pressed.connect(_on_action)
	replica.visible = not spotlight
	balloon.visible = spotlight
	smoke.visible = spotlight
	action_button.visible = not spotlight
	fan.resized.connect(_fit_light)
	_fit_light()
	_light.illuminate(0.0 if spotlight else FeltLight.LESSON_CARD_POWER)
	_refresh()


func _fit_light() -> void:
	var left := backs.front().get_parent() as Control
	var right := backs.back().get_parent() as Control
	var bounds := left.get_rect().merge(right.get_rect())
	bounds.position += fan.global_position
	_light.fit_cards(bounds, left.size.y)


func _refresh() -> void:
	var line := balloon_line if spotlight else replica
	line.text = bluff_caption.replace("! ", "!\n") if revealed else invite_caption
	action_button.text = cards_action if revealed else lesson_action
	# Not while a card is turning over: the lesson starts either at once or after the flip.
	action_button.disabled = _started or (picked >= 0 and not revealed)


func _on_pick(index: int) -> void:
	if _started:
		return
	if picked >= 0:
		return
	picked = index
	# A tap before the question came: it pops in while the card turns, then the verdict answers it.
	balloon.hurry()
	ev_picked.emit()
	_refresh()
	if spotlight:
		_dissipate_smoke()
	_light.illuminate(0.0)
	for back in backs:
		back.disabled = true
		back.mouse_default_cursor_shape = Control.CURSOR_ARROW
	_flip_card(index, _on_revealed)


## Smoke thins out and drifts up, then the node is hidden (no more shader cost).
func _dissipate_smoke() -> void:
	var fade := create_tween()
	fade.tween_property(smoke.material, "shader_parameter/dissolve", 1.0, smoke_fade_sec) \
		.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	fade.tween_callback(smoke.hide)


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


## Masha's question pops in over the cards after `delay` seconds; the cards can be opened meanwhile.
func play_invite(delay: float) -> void:
	balloon.pop(delay)


func _on_revealed() -> void:
	revealed = true
	_refresh()
	if spotlight:
		balloon.offset_transform_position.x = -verdict_shift
		balloon.pop()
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
