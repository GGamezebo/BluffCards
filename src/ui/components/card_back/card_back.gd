@tool
class_name CardBack
extends Button

## Closed card of the noir club: the deck's back (fills the card: the same outline as the face), or — with a public claim — a claim
## card (aged paper with the claimed rank in two corners and a big «?», never the hidden card).
## Disabled = just a picture; enabled = a card to open for the check (`ev_picked`): it lifts under
## the pointer and lights a gold rim. An optional number helps to pick in a wide packet.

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
## Holds the look; it lifts (in the card's own, maybe tilted, frame) when a pickable card is hovered.
@export var body: Control
## Gold rim of a card that can be picked.
@export var rim: Control
## Back of the deck in play (the table picks one per match); empty keeps the scene's art.
@export var back_texture: Texture2D:
	set(value):
		back_texture = value
		_apply_back()
## Lift of a hovered pickable card, in this card's height.
@export var hover_lift: float = 0.08
@export var hover_sec: float = 0.16

## Share of its size the top rank label keeps (`fit_index`); the table carries it into flights and the reveal.
var index_fit: float = 1.0

var _lift: Tween


func claim_index() -> Label:
	return $Body/ClaimFace/Rank as Label


## Shrinks the top rank label of a claim card to `share` of its size around the card's top edge: the
## glyph rises with it, so a dense fan can keep the last card of a back row readable. 1 = as designed.
func fit_index(share: float) -> void:
	var rank := claim_index()
	rank.pivot_offset = Vector2(rank.size.x * 0.5, -rank.position.y)
	rank.scale = Vector2.ONE * share
	index_fit = share


func _ready() -> void:
	pressed.connect(func() -> void: ev_picked.emit(index))
	mouse_entered.connect(_hover.bind(true))
	mouse_exited.connect(_hover.bind(false))
	if number_label != null:
		number_label.visible = number_visible
	_apply_back()
	_refresh_claim()


func _apply_back() -> void:
	var art := get_node_or_null("Body/Art") as TextureRect
	if art != null and back_texture != null:
		art.texture = back_texture


func setup(p_index: int, pickable: bool, numbered: bool, public_rank: int = -1) -> void:
	index = p_index
	disabled = not pickable
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND if pickable else Control.CURSOR_ARROW
	number_visible = numbered
	if number_label != null:
		number_label.text = str(p_index + 1)
	if rim != null:
		rim.visible = false
	claim_rank = public_rank


func _hover(on: bool) -> void:
	if body == null or Engine.is_editor_hint() or not is_inside_tree():
		return
	if _lift != null:
		_lift.kill()
	var lit := on and not disabled
	if rim != null:
		rim.visible = not disabled and (lit or claim_rank >= 0)
	var y := -size.y * hover_lift if lit else 0.0
	_lift = create_tween()
	_lift.tween_property(body, "position:y", y, hover_sec).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func _refresh_claim() -> void:
	var face := get_node_or_null("Body/ClaimFace") as Control
	if face == null:
		return
	var show_claim := claim_rank >= 0 and claim_rank < Cards.RANK_COUNT
	($Body/Art as Control).visible = not show_claim
	face.visible = show_claim
	if number_label != null:
		number_label.visible = number_visible and not show_claim
	if show_claim:
		var rank := Cards.label(claim_rank)
		claim_index().text = rank
		($Body/ClaimFace/RankLow as Label).text = rank
