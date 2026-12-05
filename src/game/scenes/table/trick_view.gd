class_name TrickView
extends Control

## Middle of the felt: who claims what, the last packet face down (every card of it, overlapped or
## in rows when it is wide; pickable during «Не верю»), the revealed card with the verdict, the pile.

signal ev_pick(index: int)

@export var subtitle_label: Label
@export var claim_label: Label
@export var verdict: PanelContainer
@export var verdict_icon: TextureRect
@export var verdict_label: Label
@export var backs: Control
@export var reveal_slot: Control
@export var reveal_card: CardFace
@export var pile_label: Label
@export var pile_view: PileView
@export var back_scene: PackedScene
@export var truth_icon: Texture2D
@export var lie_icon: Texture2D
@export var truth_color: Color = Color("#2f9e55")
@export var lie_color: Color = Color("#d8432f")
## Packets wider than this get numbered backs while picking.
@export var numbered_from: int = 8
@export var flip_sec: float = 0.7
@export_group("Packet layout")
## One back on the felt at full size.
@export var back_size: Vector2 = Vector2(120, 172)
## Gap between backs while the whole packet fits side by side.
@export var back_gap: float = 6.0
## Narrowest visible strip of an overlapped back (a finger must hit it); below it the packet
## splits into rows of smaller cards.
@export var min_strip_px: float = 52.0
## A lower row covers the row above except this share of a card's height.
@export var row_reveal: float = 0.42
## Most rows a packet may take.
@export var max_rows: int = 3
@export_group("Last cards")
## The packet flares with this tint when a player's hand empties into it.
@export var alarm_tint: Color = Color(1.5, 0.92, 0.78)
@export var alarm_beats: int = 3
@export var alarm_beat_sec: float = 0.26
## Each back rocks by this much per beat (radians), neighbours in opposite directions.
@export var alarm_wiggle: float = 0.08

var _reveal_key: String = ""
var _backs_key: String = ""
var packet_count: int = 0


func _ready() -> void:
	backs.resized.connect(_layout_backs)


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
		_fill_backs(packet, checking, claim)
	var pile := int(deal.get("pile", 0))
	pile_label.text = "В стопке %d" % pile if pile > 0 else "Стопка пуста"


## Where the packet lies (also when it is empty).
func packet_rect_global() -> Rect2:
	return (backs.get_parent() as Control).get_global_rect()


## Where the opened card and its verdict lie.
func reveal_rect_global() -> Rect2:
	return reveal_slot.get_global_rect().merge(verdict.get_global_rect())


## Replays a check: the packet leaves the slot and the opened card turns over with its verdict.
## Await it for the flip; the reveal view that lands afterwards keeps the card as it is.
func show_check(reveal: Dictionary) -> void:
	packet_count = 0
	_fill_backs(0, false)
	var flip := _show_reveal(reveal, bool(reveal.get("truth", false)))
	if flip != null:
		await flip.finished


func center_global() -> Vector2:
	var slot := backs.get_parent() as Control
	return slot.global_position + slot.size * 0.5


func prepare_landing(count: int, claim: int = -1) -> Array:
	packet_count = count
	_reveal_key = ""
	_backs_key = ""
	reveal_slot.hide()
	verdict.hide()
	backs.get_parent().show()
	backs.show()
	_fill_backs(count, false, claim)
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


## «Последние карты»: the packet on the felt flares and rocks a few beats (not awaited).
func alarm_packet() -> void:
	var cards := backs.get_children()
	for i in cards.size():
		var back := cards[i] as Control
		back.pivot_offset = back.size * 0.5
		var tween := back.create_tween()
		for beat in alarm_beats:
			var side := alarm_wiggle * (1.0 if (beat + i) % 2 == 0 else -1.0)
			tween.tween_property(back, "modulate", alarm_tint, alarm_beat_sec * 0.4)
			tween.parallel().tween_property(back, "rotation", side, alarm_beat_sec * 0.4)
			tween.tween_property(back, "modulate", Color.WHITE, alarm_beat_sec * 0.6)
			tween.parallel().tween_property(back, "rotation", 0.0, alarm_beat_sec * 0.6)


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


func _fill_backs(count: int, pickable: bool, claim: int = -1) -> void:
	var key := "%d:%s:%d" % [count, pickable, claim]
	if key == _backs_key:
		return
	_backs_key = key
	for child in backs.get_children():
		backs.remove_child(child)
		child.queue_free()
	for i in count:
		var back := back_scene.instantiate() as CardBack
		backs.add_child(back)
		back.custom_minimum_size = back_size
		back.setup(i, pickable, pickable and count >= numbered_from, claim)
		back.focus_mode = Control.FOCUS_ALL if pickable else Control.FOCUS_NONE
		if pickable:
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
	_layout_backs()


## Every card of the packet stays on the felt: side by side while it fits, then overlapped (the
## left strip of each back shows), then in rows of smaller cards, each row covering the lower
## part of the row above.
func _layout_backs() -> void:
	var cards := backs.get_children()
	var n := cards.size()
	if n == 0:
		return
	var area := backs.size
	var rows := 1
	var fit := 1.0
	var per_row := n
	var step := 0.0
	for r in range(1, maxi(1, max_rows) + 1):
		rows = r
		per_row = ceili(float(n) / r)
		fit = minf(1.0, area.y / (back_size.y * (1.0 + (r - 1) * row_reveal)))
		var width := back_size.x * fit
		step = minf(width + back_gap, (area.x - width) / maxf(1.0, per_row - 1.0))
		if step >= min_strip_px:
			break
	var card := back_size * fit
	var row_step := card.y * row_reveal
	var top := (area.y - card.y - (rows - 1) * row_step) * 0.5
	for i in n:
		var row := floori(float(i) / per_row)
		var in_row := mini(per_row, n - row * per_row)
		var left := (area.x - card.x - (in_row - 1) * step) * 0.5
		var back := cards[i] as Control
		back.size = back_size
		back.scale = Vector2(fit, fit)
		back.position = Vector2(left + (i % per_row) * step, top + row * row_step)


## Shows the opened card; returns the flip tween the first time this reveal is shown, else null.
func _show_reveal(reveal: Dictionary, truth: bool) -> Tween:
	reveal_slot.visible = true
	reveal_card.modulate.a = 1.0
	reveal_card.card = int(reveal.get("card", 0))
	verdict.visible = true
	verdict_icon.texture = truth_icon if truth else lie_icon
	verdict_label.text = "Правда" if truth else "Поймали на блефе"
	verdict.self_modulate = truth_color if truth else lie_color
	var key := "%d:%d" % [int(reveal.get("card", 0)), int(reveal.get("count", 0))]
	if key == _reveal_key:
		return null
	_reveal_key = key
	# Slow flip: the card turns over, then the verdict appears.
	reveal_card.pivot_offset = reveal_card.size * 0.5
	reveal_card.scale = Vector2(0.05, 1.0)
	verdict.modulate.a = 0.0
	var tween := create_tween()
	tween.tween_property(reveal_card, "scale", Vector2.ONE, flip_sec).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tween.tween_property(verdict, "modulate:a", 1.0, 0.2)
	return tween
