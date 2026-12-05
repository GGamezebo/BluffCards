@tool
class_name CardBack
extends Button

## Closed card (mandarin back with eyes). Disabled = just a picture; enabled = a card to open
## during «Не верю» (`ev_picked`). An optional number helps to pick in a wide packet.

signal ev_picked(index: int)

@export var index: int = 0
@export var number_visible: bool = false:
	set(value):
		number_visible = value
		if number_label != null:
			number_label.visible = value
@export var number_label: Label
## Public claim, never the identity of the hidden card. -1 keeps the normal back.
@export_range(-1, 12) var claim_rank: int = -1:
	set(value):
		claim_rank = value
		_refresh_claim()


func _ready() -> void:
	pressed.connect(func() -> void: ev_picked.emit(index))
	if number_label != null:
		number_label.visible = number_visible
	_refresh_claim()


func setup(p_index: int, pickable: bool, numbered: bool, public_rank: int = -1) -> void:
	index = p_index
	disabled = not pickable
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND if pickable else Control.CURSOR_ARROW
	number_visible = numbered
	if number_label != null:
		number_label.text = str(p_index + 1)

	claim_rank = public_rank


func _refresh_claim() -> void:
	var face := get_node_or_null("ClaimFace") as Control
	if face == null:
		return
	var show_claim := claim_rank >= 0 and claim_rank < Cards.RANK_COUNT
	$Art.visible = not show_claim
	face.visible = show_claim
	if number_label != null:
		number_label.visible = number_visible and not show_claim
	if show_claim:
		$ClaimFace/Rank.text = Cards.label(claim_rank)
		tooltip_text = "Заявлено: %s. Откройте карту, чтобы проверить." % Cards.plural(claim_rank)
	else:
		tooltip_text = ""
