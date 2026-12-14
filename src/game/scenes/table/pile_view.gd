@tool
class_name PileView
extends Control

## Earlier packets of the round (the current packet lies separately in the fan): a face-down stack
## lying crosswise under the packet, thicker with more cards. TrickView places it under the fan
## (`place`); a transferred packet flies onto it turning crosswise (`rest_turn`), and a taken pile
## leaves from its top card (`top_rect_global`).

## The pile's count changed (a packet card landed, a taken card left, a new view).
signal ev_count_changed(count: int)

@export var card_count: int = 0:
	set(value):
		var changed := card_count != maxi(0, value)
		card_count = maxi(0, value)
		if stack != null:
			stack.count = card_count
		if changed:
			ev_count_changed.emit(card_count)
@export var stack: CardStack
## Room for the stack's layers over its bottom card.
@export var depth_room: float = 60.0
## Size of a card of the pile (upright; it lies turned by `rest_turn`).
var card_size := Vector2(120, 172)
## The pile's cards lie crosswise.
var rest_turn: float = PI * 0.5


func _ready() -> void:
	if stack != null:
		stack.count = card_count


## Puts the pile's bottom card, crosswise, with its centre at `center` (this control's parent space).
func place(center: Vector2, card: Vector2) -> void:
	card_size = card
	if stack == null:
		return
	stack.card_size = card
	stack.size = Vector2(card.y + 24.0, card.x + depth_room)
	stack.position = center - position - Vector2(stack.size.x * 0.5, stack.size.y - card.x * 0.5)
	rest_turn = stack.card_turn()


## The bottom edge of the pile on screen space of the parent (for laying out what lies under it).
func bottom_in_parent() -> float:
	return position.y + (stack.position.y + stack.size.y if stack != null else 0.0)


func top_center_global() -> Vector2:
	return stack.top_center_global() if stack != null else global_position


## The top card as an upright rect around its centre (on the cloth it lies turned by `rest_turn`).
func top_rect_global() -> Rect2:
	return stack.top_rect_global() if stack != null else get_global_rect()
