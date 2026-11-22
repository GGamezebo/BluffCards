class_name TrickView
extends Control

## Middle of the felt: who claims what, the last packet face down (spread and pickable during
## «Не верю»), the revealed card with the verdict, the pile counter.

signal ev_pick(index: int)

@export var subtitle_label: Label
@export var claim_label: Label
@export var verdict: PanelContainer
@export var verdict_icon: TextureRect
@export var verdict_label: Label
@export var backs: HFlowContainer
@export var reveal_slot: Control
@export var reveal_card: CardFace
@export var pile_label: Label
@export var pile_view: PileView
@export var back_scene: PackedScene
@export var truth_icon: Texture2D
@export var lie_icon: Texture2D
@export var truth_color: Color = Color("#2f9e55")
@export var lie_color: Color = Color("#d8432f")
## Backs shown for a packet while nobody checks it.
@export var shown_backs: int = 5
## Packets wider than this get numbered backs while picking.
@export var numbered_from: int = 8
@export var flip_sec: float = 0.7

var _reveal_key: String = ""
var _backs_key: String = ""
var packet_count: int = 0


func render(view: TableView, checking: bool) -> void:
	var deal := view.deal()
	var phase := str(deal.get("phase", ""))
	var claim := int(deal.get("claim", -1))
	var packet := int(deal.get("packet", 0))
	packet_count = packet
	pile_view.card_count = maxi(0, int(deal.get("pile", 0)) - packet)
	var last := int(deal.get("last", -1))
	var reveal: Variant = deal.get("reveal", null)
	verdict.visible = false
	reveal_slot.visible = false
	backs.visible = true
	if phase == "reveal" and reveal is Dictionary:
		var truth := bool(reveal.get("truth", false))
		subtitle_label.text = "Проверяется заявка"
		var checker := int(reveal.get("checker", -1))
		claim_label.text = Cards.claim_text(claim, packet)
		subtitle_label.text += " · " + ("Вы" if checker == view.me() else view.seat_name(checker))
		_show_reveal(reveal, truth)
		pile_label.text = "Стопку забирает %s · %s" % [view.seat_name(int(reveal.get("loser", -1))), Cards.cards_word(int(reveal.get("count", 0)))]
		_fill_backs(0, false)
		return
	_reveal_key = ""
	if phase == "open" or packet == 0:
		subtitle_label.text = ""
		claim_label.text = "Новый круг" if phase == "open" else ""
		_fill_backs(0, false)
	else:
		subtitle_label.text = "%s · последняя пачка %s" % [view.seat_name(last), Cards.cards_word(packet)]
		claim_label.text = Cards.claim_text(claim, packet)
		_fill_backs(packet if checking else mini(packet, shown_backs), checking)
	var pile := int(deal.get("pile", 0))
	pile_label.text = "В стопке %d" % pile if pile > 0 else "Стопка пуста"


func center_global() -> Vector2:
	var slot := backs.get_parent() as Control
	return slot.global_position + slot.size * 0.5


func prepare_landing(count: int) -> Array:
	packet_count = count
	_reveal_key = ""
	_backs_key = ""
	reveal_slot.hide()
	verdict.hide()
	backs.get_parent().show()
	backs.show()
	_fill_backs(mini(count, shown_backs), false)
	var targets: Array = []
	for back in backs.get_children():
		back.modulate.a = 0.0
		targets.append(back)
	return targets


## Capture the outgoing packet before its controls are replaced by the new one.
func outgoing_packet() -> Array:
	var sources: Array = []
	if not backs.is_visible_in_tree():
		return sources
	var slot := backs.get_parent() as Control
	for back in backs.get_children():
		if slot.get_global_rect().encloses(back.get_global_rect()):
			sources.append({"rect": back.get_global_rect()})
	return sources


## What leaves the felt first when the pile is taken: the opened card, then packet backs on the
## felt. Each `depart` hides its piece; the rest of the pile leaves from `pile_view`.
func loose_sources() -> Array:
	var sources: Array = []
	if reveal_slot.visible:
		var face := reveal_card
		sources.append({"rect": face.get_global_rect(), "card": face.card, "depart": func() -> void:
			face.modulate.a = 0.0
			verdict.hide()
		})
	if backs.is_visible_in_tree():
		for child in backs.get_children():
			var back := child as Control
			sources.append({"rect": back.get_global_rect(), "depart": func() -> void: back.modulate.a = 0.0})
	return sources


func _fill_backs(count: int, pickable: bool) -> void:
	var key := "%d:%s" % [count, pickable]
	if key == _backs_key:
		return
	_backs_key = key
	for child in backs.get_children():
		backs.remove_child(child)
		child.queue_free()
	for i in count:
		var back := back_scene.instantiate() as CardBack
		backs.add_child(back)
		back.custom_minimum_size = Vector2(120, 172)
		back.setup(i, pickable, pickable and count >= numbered_from)
		back.focus_mode = Control.FOCUS_ALL if pickable else Control.FOCUS_NONE
		if pickable:
			back.custom_minimum_size = Vector2(120, 172)
			var glow := StyleBoxFlat.new()
			glow.bg_color = Color("#ffd572")
			glow.border_color = Color("#ffe7a3")
			glow.set_border_width_all(4)
			glow.set_corner_radius_all(16)
			glow.shadow_color = Color(1, 0.74, 0.3, 0.55)
			glow.shadow_size = 14
			for state in ["normal", "hover", "pressed", "focus"]:
				back.add_theme_stylebox_override(state, glow)
			var pulse := back.create_tween().set_loops(2)
			pulse.tween_property(back, "modulate", Color(1.12, 1.08, 1.0), 0.7)
			pulse.tween_property(back, "modulate", Color.WHITE, 0.7)
			back.ev_picked.connect(func(index: int) -> void: ev_pick.emit(index))


func _show_reveal(reveal: Dictionary, truth: bool) -> void:
	reveal_slot.visible = true
	reveal_card.modulate.a = 1.0
	reveal_card.card = int(reveal.get("card", 0))
	verdict.visible = true
	verdict_icon.texture = truth_icon if truth else lie_icon
	verdict_label.text = "Правда" if truth else "Поймали на блефе"
	verdict.self_modulate = truth_color if truth else lie_color
	var key := "%d:%d" % [int(reveal.get("card", 0)), int(reveal.get("count", 0))]
	if key == _reveal_key:
		return
	_reveal_key = key
	# Slow flip: the card turns over, then the verdict appears.
	reveal_card.pivot_offset = reveal_card.size * 0.5
	reveal_card.scale = Vector2(0.05, 1.0)
	verdict.modulate.a = 0.0
	var tween := create_tween()
	tween.tween_property(reveal_card, "scale", Vector2.ONE, flip_sec).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tween.tween_property(verdict, "modulate:a", 1.0, 0.2)
