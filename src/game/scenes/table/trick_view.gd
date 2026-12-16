class_name TrickView
extends Control

## Middle of the noir cloth: the last packet as a fan of claim cards (pickable for the check), the
## earlier packets of the round lying crosswise under it, gold sparks and rays, the opened card with
## its verdict stamp, the pile count. No claim text: the claimant says it over the portrait.
## Up to 13 cards make one fan (3 lie almost in a row); from 14 on the packet opens into two fans on
## one pivot, so every card of even a 39-card packet shows its rank corner to tap.

signal ev_pick(index: int)
## The opened card starts to turn over.
signal ev_card_flipped
## The verdict stamp falls on the opened card.
signal ev_verdict(truth: bool)
## The pointer runs over a card that can be opened.
signal ev_card_hovered
signal ev_card_size_changed(dimensions: Vector2)

@export var verdict: PanelContainer
@export var verdict_label: Label
@export var backs: Control
## Persistent soft light around the packet while a card can be checked.
@export var check_light: TextureRect
## Light extends beyond the packet so the cue remains visible behind its cards.
@export var check_light_scale := Vector2(1.65, 1.8)
## Between the pile and the fan: the old packet flies down onto the pile here, under the new fan.
@export var stack_layer: Control
@export var reveal_slot: Control
@export var reveal_card: CardFace
@export var pile_label: Label
@export var pile_view: PileView
@export var rays: Control
@export var spark_top: Control
@export var spark_bottom: Control
@export var back_scene: PackedScene
## Back of the deck in play (set by the table): a closed card of the packet shows it.
var back_texture: Texture2D
## Rays behind the packet and sparks over and under it (set by the table): off in the club room,
## whose concept has a warm light on the felt instead.
var show_flourish: bool = true:
	set(value):
		show_flourish = value
		for node in [rays, spark_top, spark_bottom]:
			if node != null:
				(node as Control).visible = value and (node as Control).visible
@export var flip_sec: float = 0.7
@export_group("Fan")
## One claim card at full size; the fan shrinks it to fit the cloth.
@export var back_size: Vector2 = Vector2(170, 240)
## Centre of the fan box, as a share of this control's height.
@export_range(0.3, 0.6) var fan_y: float = 0.44
## Free space kept at each side of the fan.
@export var side_room: float = 26.0
## Height kept free over and under the fan (sparks, pile count): this share of the cloth, capped.
@export_range(0.0, 0.5) var vertical_room_share: float = 0.3
@export var vertical_room_max: float = 178.0
## Packets up to this size make one fan; bigger ones two.
@export var one_row_max: int = 13
@export var max_spread_deg: float = 140.0
## The crosswise pile under the fan: its card size as a share of a fan card, and how far its
## bottom card peeks out under the fan (share of its height).
@export var pile_scale: float = 0.86
@export_range(0.0, 1.0) var pile_peek: float = 0.45
## Sparks over and under packets up to this size.
@export var spark_max_packet: int = 9
## Pickable cards pulse one after another (seconds between neighbours).
@export var pick_wave_sec: float = 0.05
## The opened card lies this much bigger than a card of the fan.
@export var reveal_scale: float = 1.12
## Taker line under the opened card: gap below the fan (or below the lower spark).
@export var label_gap: float = 16.0
## Pile count: a round token (`count_type`) on the middle of the pile's bottom edge; the line
## «Стопку забирает …» while a check is open (`taker_type`).
@export var count_type: StringName = &"NoirCountToken"
@export var taker_type: StringName = &"NoirTakerLabel"
## Least gap between the token and the fan's light cards (and the hand below the board).
@export var count_gap: float = 4.0
@export_group("Last cards")
## The packet flares with this tint when a player's hand empties into it.
@export var alarm_tint: Color = Color(1.5, 0.92, 0.78)
@export var alarm_beats: int = 3
@export var alarm_beat_sec: float = 0.26
## Each back rocks by this much per beat (radians), neighbours in opposite directions.
@export var alarm_wiggle: float = 0.08

## Club room phone layout (set by the table, `set_fan_slot`): the fan fills this box (local px), its
## cards at most `_fan_card` tall. An empty box lays the fan out by the shares above.
var _fan_slot := Rect2()
var _fan_card: float = 0.0
## Token across (screen px, the table's deck token); 0 keeps the token's own size.
var _count_diameter: float = 0.0
## The token's design size (its node in the scene); the taker line sizes to its text.
var _token_size := Vector2.ZERO
var _taker: bool = false
## Where the deck's token stands (this control's space): the taker line keeps clear of it.
var _keep_clear := Rect2()
var _reveal_key: String = ""
var _backs_key: String = ""
var packet_count: int = 0
## Fan box centre and size in this control's space; card height of the fan.
var _center := Vector2.ZERO
var _box := Vector2.ZERO
var _fh: float = 0.0


func _ready() -> void:
	_token_size = pile_label.custom_minimum_size
	pile_view.ev_count_changed.connect(_on_pile_count)
	backs.resized.connect(_layout_backs)
	_layout_backs()


## Fan geometry for `n` cards, in card heights: rows (back first) with `rf` = pivot to card top and
## their card count, `spread` in degrees, the box (`wide` × `tall`) and its centre `mid` over the pivot.
static func fan_shape(n: int, one_row: int = 13, max_spread: float = 140.0) -> Dictionary:
	var rows := 2 if n > one_row else 1
	var m := ceili(float(maxi(n, 1)) / rows)
	var spread := 0.0
	if m > 1:
		spread = minf(max_spread, 10.0 + 6.8 * (m - 1) if rows > 1 else 7.0 + 5.3 * (m - 1))
	var rf := 3.4 - (m - 3) * 0.1 if m <= 5 else maxf(1.75, 3.2 - (m - 5) * 0.15)
	# Short packets tilt more around a closer pivot so the question marks stay visible.
	if rows == 1 and m in [2, 3]:
		spread = minf(max_spread, 13.5 * (m - 1))
		rf = 2.7
	var reach: Array[float] = []
	if rows > 1:
		reach.append(rf + 0.58)
	reach.append(rf)
	var half := deg_to_rad(spread * 0.5)
	var w := 0.71
	var low := INF
	for r in reach:
		low = minf(low, minf(r - 1.0, (r - 1.0) * cos(half) - w * 0.5 * sin(half)))
	var out_rows: Array = []
	for i in reach.size():
		out_rows.append({"rf": reach[i], "count": (n - m) if i == 1 else mini(n, m)})
	return {"rows": out_rows, "spread": spread, "mid": (reach[0] + low) * 0.5, "tall": reach[0] - low,
		"wide": 2.0 * reach[0] * sin(half) + w * cos(half)}


func render(view: TableView, checking: bool) -> void:
	set_check_available(checking)
	var deal := view.deal()
	var phase := str(deal.get("phase", ""))
	var claim := int(deal.get("claim", -1))
	var packet := int(deal.get("packet", 0))
	packet_count = packet
	pile_view.card_count = maxi(0, int(deal.get("pile", 0)) - packet)
	var reveal: Variant = deal.get("reveal", null)
	verdict.visible = false
	reveal_slot.visible = false
	backs.visible = true
	if phase == "reveal" and reveal is Dictionary:
		_fill_backs(0, false)
		_show_reveal(reveal, bool(reveal.get("truth", false)))
		var taker := int(reveal.get("loser", -1))
		var who := "забираете вы" if taker == view.me() else "забирает %s" % view.seat_name(taker)
		_set_pile_text("Стопку %s · %s" % [who, Cards.cards_word(int(reveal.get("count", 0)))], true)
		return
	_reveal_key = ""
	if phase == "open" or packet == 0:
		_fill_backs(0, false)
	else:
		_fill_backs(packet, checking, claim)
	_on_pile_count(pile_view.card_count, true)


## Where the packet lies (also when it is empty): the fan box.
func packet_rect_global() -> Rect2:
	var xform := backs.get_global_transform()
	var size_global := _box * xform.get_scale()
	return Rect2(xform * _center - size_global * 0.5, size_global)


## Where the opened card and its verdict lie.
func reveal_rect_global() -> Rect2:
	return TableMotion.card_rect(reveal_card).merge(TableMotion.card_rect(verdict))


## Replays a check: the packet leaves the slot and the opened card turns over with its verdict.
## Await it for the flip; the reveal view that lands afterwards keeps the card as it is.
func show_check(reveal: Dictionary) -> void:
	packet_count = 0
	_fill_backs(0, false)
	var flip := _show_reveal(reveal, bool(reveal.get("truth", false)))
	if flip != null:
		await flip.finished


func center_global() -> Vector2:
	return backs.get_global_transform() * _center


func prepare_landing(count: int, claim: int = -1) -> Array:
	packet_count = count
	_reveal_key = ""
	_backs_key = ""
	reveal_slot.hide()
	verdict.hide()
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
	for back in backs.get_children():
		sources.append({"rect": TableMotion.card_rect(back), "turn": TableMotion.card_turn(back),
			"claim_rank": (back as CardBack).claim_rank, "layout": (back as Control).size})
	return sources


## «Последние карты»: the packet on the cloth flares and rocks a few beats (not awaited).
func alarm_packet() -> void:
	var cards := backs.get_children()
	for i in cards.size():
		var back := cards[i] as Control
		var base := back.rotation
		var tween := back.create_tween()
		for beat in alarm_beats:
			var side := alarm_wiggle * (1.0 if (beat + i) % 2 == 0 else -1.0)
			tween.tween_property(back, "modulate", alarm_tint, alarm_beat_sec * 0.4)
			tween.parallel().tween_property(back, "rotation", base + side, alarm_beat_sec * 0.4)
			tween.tween_property(back, "modulate", Color.WHITE, alarm_beat_sec * 0.6)
			tween.parallel().tween_property(back, "rotation", base, alarm_beat_sec * 0.6)


## What leaves the cloth first when the pile is taken: the opened card, then the packet cards. Each
## `depart` hides its piece; the rest of the pile leaves from `pile_view`.
func loose_sources() -> Array:
	var sources: Array = []
	if reveal_slot.visible:
		var face := reveal_card
		sources.append({"rect": TableMotion.card_rect(face), "card": face.card, "depart": func() -> void:
			face.modulate.a = 0.0
			verdict.hide()
		})
	if backs.is_visible_in_tree():
		for child in backs.get_children():
			var back := child as Control
			sources.append({"rect": TableMotion.card_rect(back), "turn": TableMotion.card_turn(back),
				"depart": func() -> void: back.modulate.a = 0.0})
	return sources


func _set_pile_text(text: String, taker: bool) -> void:
	_taker = taker
	pile_label.text = text
	pile_label.visible = not text.is_empty()
	pile_label.theme_type_variation = taker_type if taker else count_type
	pile_label.custom_minimum_size = Vector2.ZERO if taker else _token_size
	_layout_backs()


## The pile token counts only the cards stacked crosswise under the fan (the transferred packets),
## following the pile as it grows and shrinks; while the taker line shows (`force` = a new view
## off the check) it stays.
func _on_pile_count(count: int, force: bool = false) -> void:
	if _taker and not force:
		return
	_set_pile_text(str(count) if count > 0 else "", false)


## Both count tokens are this wide (the table sizes them by its deck card); the taker line keeps
## clear of `keep_clear`, the deck's token (this control's space, empty while the deck is gone).
func set_count_diameter(diameter: float, keep_clear: Rect2 = Rect2()) -> void:
	if is_equal_approx(diameter, _count_diameter) and keep_clear.is_equal_approx(_keep_clear):
		return
	_count_diameter = diameter
	_keep_clear = keep_clear
	_layout_backs()


## Update input and its light together, including the wait for an intent acknowledgement.
## This does not rebuild cards or disturb an ongoing flight/reveal animation.
func set_check_available(available: bool) -> void:
	check_light.visible = available
	for child in backs.get_children():
		var back := child as CardBack
		back.disabled = not available
		back.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND if available else Control.CURSOR_ARROW
		if not available:
			back.rim.hide()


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
		if back_texture != null:
			back.back_texture = back_texture
		backs.add_child(back)
		back.custom_minimum_size = Vector2.ZERO
		back.setup(i, pickable, false, claim)
		back.focus_mode = Control.FOCUS_ALL if pickable else Control.FOCUS_NONE
		if pickable:
			# A slow wave runs over the pickable fan, card after card.
			var pulse := back.create_tween().set_loops(2)
			pulse.tween_interval(i * pick_wave_sec)
			pulse.tween_property(back, "modulate", Color(1.14, 1.1, 1.0), 0.6)
			pulse.tween_property(back, "modulate", Color.WHITE, 0.6)
			back.ev_picked.connect(func(index: int) -> void: ev_pick.emit(index))
			back.mouse_entered.connect(_on_back_hovered.bind(back))
	_layout_backs()


func _on_back_hovered(back: CardBack) -> void:
	if not back.disabled:
		ev_card_hovered.emit()


## Fan box and card height of the club room phone layout; an empty `slot` gives the layout back to
## the shares.
func set_fan_slot(slot: Rect2, card_height: float) -> void:
	if slot.is_equal_approx(_fan_slot) and is_equal_approx(card_height, _fan_card):
		return
	_fan_slot = slot
	_fan_card = card_height
	_layout_backs()


## Lays the packet out as a fan (one row or two), then the earlier packets, sparks, rays and the
## pile count around it.
func _layout_backs() -> void:
	if backs == null:
		return
	var cards := backs.get_children()
	var n := cards.size()
	var area := backs.size
	var shape := fan_shape(maxi(n, 1), one_row_max, max_spread_deg)
	# The mock's fan box holds a fan of one row; a packet of two rows takes the whole board again,
	# or its cards would leave no rim to tap.
	var in_slot := _fan_slot.has_area() and (shape["rows"] as Array).size() <= 1
	if in_slot:
		_fh = maxf(40.0, minf(_fan_card, minf(_fan_slot.size.x / float(shape["wide"]), _fan_slot.size.y / float(shape["tall"]))))
		_center = _fan_slot.get_center()
	else:
		_fh = maxf(40.0, minf(back_size.y, minf((area.x - 2.0 * side_room) / float(shape["wide"]), (area.y - minf(vertical_room_max, area.y * vertical_room_share)) / float(shape["tall"]))))
		_center = Vector2(area.x * 0.5, area.y * fan_y)
	var k := _fh / back_size.y
	ev_card_size_changed.emit(back_size * k)
	_box = Vector2(float(shape["wide"]), float(shape["tall"])) * _fh
	check_light.size = _box * check_light_scale
	check_light.position = _center - check_light.size * 0.5
	var pivot := _center + Vector2(0, float(shape["mid"]) * _fh)
	var spread := float(shape["spread"])
	var i := 0
	for row in shape["rows"]:
		var count := int(row["count"])
		for j in count:
			if i >= n:
				break
			var back := cards[i] as Control
			var angle := 0.0 if count <= 1 else -spread * 0.5 + j * spread / (count - 1)
			back.size = back_size
			back.pivot_offset = Vector2(back_size.x * 0.5, float(row["rf"]) * back_size.y)
			back.scale = Vector2(k, k)
			back.position = pivot - back.pivot_offset
			back.rotation = deg_to_rad(angle)
			i += 1
	# The earlier packets lie crosswise under the fan, their bottom card peeking out below it.
	var pile_card := back_size * k * pile_scale
	var top := _center.y - _box.y * 0.5
	var bottom := _center.y + _box.y * 0.5
	var fan_bottom := bottom
	pile_view.place(Vector2(_center.x, bottom - pile_card.x * (0.5 - pile_peek)), pile_card)
	if pile_view.card_count > 0 and not reveal_slot.visible:
		bottom += pile_card.x * pile_peek
	# Sparks over and under a short packet, then the pile count.
	var sparked := show_flourish and n > 0 and n <= spark_max_packet and not reveal_slot.visible
	for spark in [spark_top, spark_bottom]:
		(spark as Control).visible = sparked
	spark_top.position = Vector2(_center.x - spark_top.size.x * 0.5, top - spark_top.size.y - 6.0)
	spark_bottom.position = Vector2(_center.x - spark_bottom.size.x * 0.5, bottom + 6.0)
	var below := bottom + (spark_bottom.size.y + label_gap if sparked else label_gap)
	if reveal_slot.visible:
		below = _center.y + reveal_card.size.y * 0.5 + 58.0
	pile_label.reset_size()
	if _taker:
		_place_taker(area, below)
	else:
		_place_count(area, fan_bottom)
	rays.visible = show_flourish and (n > 0 or reveal_slot.visible)
	var glow := clampf(maxf(back_size.y * 3.0 * k, _box.x * 1.3), back_size.y * 2.0, area.x * 1.2)
	rays.size = Vector2(glow, glow)
	rays.pivot_offset = rays.size * 0.5
	rays.position = _center - rays.size * 0.5
	# The opened card lies in the middle of the fan, its stamp over its lower edge.
	var face := back_size * k * reveal_scale
	reveal_card.size = face
	reveal_slot.position = _center - face * 0.5
	reveal_slot.size = face
	verdict.reset_size()
	verdict.pivot_offset = verdict.size * 0.5
	verdict.position = Vector2(_center.x - verdict.size.x * 0.5, _center.y + face.y * 0.5 - verdict.size.y * 0.6)


## «Стопку забирает …» under the opened card, moved right of the deck's token (or above it) when
## they would meet.
func _place_taker(area: Vector2, below: float) -> void:
	pile_label.scale = Vector2.ONE
	var line := Rect2(Vector2(_center.x - pile_label.size.x * 0.5, minf(below, area.y - pile_label.size.y - 4.0)), pile_label.size)
	var clear := _keep_clear.grow(count_gap)
	if clear.has_area() and line.intersects(clear):
		line.position.x = minf(maxf(line.position.x, clear.end.x), area.x - line.size.x)
		if line.intersects(clear):
			line.position.y = clear.position.y - line.size.y
	pile_label.position = line.position


## The pile count token: always centred on the middle of the pile's bottom edge (upright), never
## over the fan's light cards and clear of the board's foot.
func _place_count(area: Vector2, fan_bottom: float) -> void:
	var d := _count_diameter if _count_diameter > 0.0 else pile_label.size.x
	pile_label.pivot_offset = pile_label.size * 0.5
	pile_label.scale = Vector2.ONE * d / maxf(1.0, pile_label.size.x)
	var lowest := fan_bottom + d * 0.5 + count_gap
	var at := Vector2(_center.x, lowest)
	if pile_view.card_count > 0 and pile_view.stack != null:
		at = get_global_transform().affine_inverse() * pile_view.stack.bottom_center_global()
		at.y = maxf(at.y, lowest)
	at.y = minf(at.y, area.y - d * 0.5 - count_gap)
	pile_label.position = at - pile_label.size * 0.5


## Shows the opened card; returns the flip tween the first time this reveal is shown, else null.
func _show_reveal(reveal: Dictionary, truth: bool) -> Tween:
	reveal_slot.visible = true
	reveal_card.modulate.a = 1.0
	reveal_card.card = int(reveal.get("card", 0))
	verdict.visible = true
	verdict_label.text = "Правда!" if truth else "Блеф!"
	verdict_label.theme_type_variation = &"NoirStampTruth" if truth else &"NoirStampBluff"
	verdict.self_modulate = verdict_label.get_theme_color("font_color")
	_layout_backs()
	var key := "%d:%d" % [int(reveal.get("card", 0)), int(reveal.get("count", 0))]
	if key == _reveal_key:
		return null
	_reveal_key = key
	# Slow flip: the card turns over, then the stamp falls on it.
	reveal_card.pivot_offset = reveal_card.size * 0.5
	reveal_card.scale = Vector2(0.05, 1.0)
	verdict.modulate.a = 0.0
	verdict.scale = Vector2.ONE * 1.6
	ev_card_flipped.emit()
	var tween := create_tween()
	tween.tween_property(reveal_card, "scale", Vector2.ONE, flip_sec).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tween.tween_callback(func() -> void: ev_verdict.emit(truth))
	tween.tween_property(verdict, "modulate:a", 1.0, 0.16)
	tween.parallel().tween_property(verdict, "scale", Vector2.ONE, 0.32).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	return tween
