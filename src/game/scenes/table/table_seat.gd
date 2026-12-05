class_name TableSeat
extends Button

## An opponent at the felt: face, name, a face-down stack of the cards in hand with its count and
## open minuses, turn ring + timer bar, «объявил» mark for the author of the last packet, reaction
## bubble. During table animations the counts follow the flying cards (`add_cards`, `add_minus`).

signal ev_seat_pressed(seat: int)

@export var avatar: Avatar
@export var name_label: Label
@export var info_label: Label
@export var minus_badge: Control
@export var hand_stack: CardStack
@export var status_label: Label
@export var timer_bar: ProgressBar
@export var target_mark: Control
@export var bubble: Control
@export var bubble_label: Label
@export var bubble_icon: TextureRect
@export var bubble_sec: float = 2.0

var seat: int = -1
var _bubble_token: int = 0
var _cards: int = 0
var _minus: int = 0
var _gone_text: String = ""


func _ready() -> void:
	pressed.connect(func() -> void: ev_seat_pressed.emit(seat))
	bubble.hide()


## `info` = the seat dictionary of the view; `turn_ratio` < 0 hides the timer.
func setup(info: Dictionary, title: String, is_actor: bool, is_target: bool, turn_ratio: float, dense: bool) -> void:
	seat = int(info.get("seat", -1))
	avatar.setup(int(info.get("avatar", 0)), str(info.get("name", "")))
	avatar.ring = is_actor
	var gone := bool(info.get("out", false)) or not bool(info.get("alive", true))
	avatar.dimmed = gone
	avatar.custom_minimum_size = Vector2(48, 48) if dense else Vector2(62, 62)
	name_label.text = title
	var minus: Array = info.get("minus", [])
	_gone_text = ""
	if not bool(info.get("alive", true)):
		_gone_text = "выбыл"
	elif bool(info.get("out", false)):
		_gone_text = "вышел"
	show_counts(int(info.get("cards", 0)), minus.size())
	tooltip_text = "%s · %d карт · %d минусов" % [title, int(info.get("cards", 0)), minus.size()]
	var status := ""
	if bool(info.get("bot", false)):
		status = "бот"
	if bool(info.get("left", false)):
		status = "ушёл · играет бот"
	elif bool(info.get("away", false)):
		status = "отошёл"
	elif not bool(info.get("connected", true)):
		status = "нет связи"
	if is_actor:
		status = "ХОДИТ"
	if not _gone_text.is_empty():
		status = _gone_text.capitalize()
	status_label.text = status
	status_label.visible = true
	status_label.text = status if not status.is_empty() else " "
	timer_bar.visible = true
	timer_bar.modulate.a = 1.0 if is_actor and turn_ratio >= 0.0 else 0.0
	timer_bar.value = clampf(turn_ratio, 0.0, 1.0) * 100.0
	target_mark.visible = is_target


func set_turn_ratio(ratio: float) -> void:
	if timer_bar.visible:
		timer_bar.value = clampf(ratio, 0.0, 1.0) * 100.0


func show_reaction(text: String, icon: Texture2D) -> void:
	bubble_label.text = text
	bubble_label.visible = not text.is_empty()
	bubble_icon.texture = icon
	bubble_icon.visible = icon != null
	bubble.show()
	_bubble_token += 1
	var token := _bubble_token
	get_tree().create_timer(bubble_sec).timeout.connect(func() -> void:
		if token == _bubble_token and is_instance_valid(bubble):
			bubble.hide()
	)


func center_global() -> Vector2:
	return avatar.global_position + avatar.size * 0.5


func show_counts(cards: int, minus: int) -> void:
	_cards = maxi(0, cards)
	_minus = maxi(0, minus)
	hand_stack.count = _cards
	hand_stack.visible = true
	info_label.text = str(_cards)
	minus_badge.count = _minus
	if not _gone_text.is_empty():
		status_label.text = _gone_text.capitalize()



## A card leaves (negative) or lands on the hand stack.
func add_cards(delta: int) -> void:
	show_counts(_cards + delta, _minus)
	if delta > 0:
		hand_stack.bump()


func add_minus(delta: int = 1) -> void:
	show_counts(_cards, _minus + delta)


func cards_shown() -> int:
	return _cards


func minus_shown() -> int:
	return _minus


## The player has just left the deal: the seat greys out before the next view says so.
func show_gone(text: String) -> void:
	_gone_text = text
	avatar.dimmed = true
	show_counts(_cards, _minus)


## Departures leave from the top card.
func stack_rect() -> Rect2:
	return hand_stack.top_rect_global()


func landing_rect() -> Rect2:
	return hand_stack.next_rect_global()
