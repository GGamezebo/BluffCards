class_name TrickView
extends Control

## Middle of the club felt: the last packet as a fan of claim cards (pickable for the check), the
## earlier packets of the round lying crosswise under it, the opened card, the pile count. No texts: the claimant says the claim over the portrait.
## Cards of the cloth have one size per screen; a bigger packet only lies closer and in more rows
## (`PacketFan`), so every card of even a 39-card packet shows its rank corner to tap.

signal ev_pick(index: int)
## A remote checker draws one closed card out of the fan.
signal ev_card_drawn
## The opened card starts to turn over.
signal ev_face_showing(loser: int)
signal ev_card_flipped
## The sound follows the same local outcome as the halo.
signal ev_verdict(success: bool)
## The pointer runs over a card that can be opened.
signal ev_card_hovered
## Size of a card on the cloth: it belongs to the screen, so it changes only with the layout.
signal ev_card_size_changed(dimensions: Vector2)

const FeltLight = preload("res://src/game/scenes/table/felt_light.gd")

@export var backs: Control
## Persistent soft light around the packet while a card can be checked.
@export var check_light: FeltLight
## Between the pile and the fan: the old packet flies down onto the pile here, under the new fan.
@export var stack_layer: Control
@export var reveal_slot: Control
@export var flip_dim: ColorRect
@export var flip_light: FeltLight
@export var lift_shadow: Panel
@export var reveal_back: CardBack
@export var reveal_card: CardFace
@export var pile_label: Label
@export var pile_view: PileView
@export var back_scene: PackedScene
## Back of the deck in play (set by the table): a closed card of the packet shows it.
var back_texture: Texture2D
@export var flip_sec: float = 0.7
@export var draw_sec: float = 0.18
@export var suspense_sec: float = 0.12
@export_group("Fan")
## One claim card at full size: the cards of the cloth are never bigger.
@export var back_size: Vector2 = Vector2(170, 240)
## Arrangement of the packet: arc, rows, how close the cards may lie (packet_fan.tres).
@export var fan_config: PacketFanConfig
## Centre of the fan box, as a share of this control's height.
@export_range(0.3, 0.6) var fan_y: float = 0.44
## Width the fan keeps to while its cards have room in it, as a share of the board's.
@export_range(0.3, 1.0) var column_share: float = 0.68
## Free space kept at each side of the widest fan, and over and under the tallest one (a club phone
## slot brings its own side room, `set_fan_slot`).
@export var side_room: float = 26.0
@export var edge_room: float = 8.0
## Height kept free over and under a short packet (pile count): this share of the cloth,
## capped. The rest is the height of a card.
@export_range(0.0, 0.5) var vertical_room_share: float = 0.3
@export var vertical_room_max: float = 178.0
## The crosswise pile under the fan: its card size as a share of a fan card, and how far its
## bottom card peeks out under the fan (share of its height).
@export var pile_scale: float = 0.86
@export_range(0.0, 1.0) var pile_peek: float = 0.45
## Least gap between the pile's count token and the fan's light cards (and the hand below the board).
@export var count_gap: float = 4.0
@export_group("Verdict light")
## The halo behind the opened card is neutral white until the face shows; then it melts into the
## local outcome over this time (250–350 ms).
@export_range(0.25, 0.35) var verdict_sec: float = 0.3
## Losing the check, as checker or claimant.
@export var loss_color: Color = Color("#ff3832")
## Winning the check: brighter white.
@export var success_color: Color = Color("#ffffff")
@export_range(1.0, 2.0) var success_boost: float = 1.46
@export_range(1.0, 2.0) var loss_boost: float = 1.12
@export_group("Last cards")
## One soft neutral white accent behind the fan when a player's hand empties into it: the next move
## is a mandatory check, not a loss. The cards themselves stay as they are.
@export var last_light: FeltLight
## Rise and fall of the accent (about 0.45 s in all).
@export var last_rise_sec: float = 0.2
@export var last_fall_sec: float = 0.25
## Peak brightness of the accent (the felt light's alpha).
@export_range(0.1, 0.8) var last_power: float = 0.5
## The accent is over (it ran out, or the cloth was rebuilt and cut it short).
signal ev_last_light_done

## Club room phone layout (set by the table, `set_fan_slot`): the fan stands in this box (local px),
## its cards `_fan_card` tall, `_fan_side` kept free at each side of the widest fan (below 0:
## `side_room`). An empty box lays the fan out by the shares above.
var _fan_slot := Rect2()
var _fan_card: float = 0.0
var _fan_side: float = -1.0
## Count token across (screen px, the table's deck token); 0 keeps the token's own size.
var _count_diameter: float = 0.0
var _reveal_key: String = ""
var _opened := -1
var _flip_progress := 1.0
var _draw_first := false
## Verdict light: how far the halo has turned from neutral white (0…1), what the server said, the
## strength of the focus it follows, and the tween that moves it.
var _verdict_mix := 0.0
var _verdict_success := false
var _local_seat := -1
var _claimant := -1
var _flip_strength := 0.0
var _verdict_tween: Tween
var _last_tween: Tween
var _backs_key: String = ""
## The caption of the first mission is over the cloth: its light is brighter.
var _lesson := false
var packet_count: int = 0
## Fan box centre and size in this control's space; card height of the fan.
var _center := Vector2.ZERO
var _box := Vector2.ZERO
var _fh: float = 0.0


func _ready() -> void:
	if fan_config == null:
		fan_config = PacketFanConfig.new()
	pile_view.ev_count_changed.connect(_on_pile_count)
	backs.resized.connect(_layout_backs)
	_layout_backs()


func render(view: TableView, checking: bool) -> void:
	_lesson = not (view.lesson_task().get("cue", []) as Array).is_empty()
	set_check_available(checking, bool(view.deal().get("mandatory", false)))
	var deal := view.deal()
	_local_seat = view.me()
	_claimant = int(deal.get("last", -1))
	var phase := str(deal.get("phase", ""))
	var claim := int(deal.get("claim", -1))
	var packet := int(deal.get("packet", 0))
	packet_count = packet
	pile_view.card_count = maxi(0, int(deal.get("pile", 0)) - packet)
	var reveal: Variant = deal.get("reveal", null)
	if phase == "reveal":
		_stop_last_light()
	if not (phase == "reveal" and reveal is Dictionary):
		_clear_verdict()
	_set_flip_focus(Vector2.ZERO, 0.0)
	lift_shadow.hide()
	reveal_slot.visible = false
	backs.visible = true
	if phase == "reveal" and reveal is Dictionary:
		_fill_backs(packet, false, claim)
		_show_reveal(reveal)
	else:
		_opened = -1
		_reveal_key = ""
		_fill_backs(0 if phase == "open" else packet, checking, claim)
	_on_pile_count(pile_view.card_count)


## Keep the original packet in place. Only the checked slot hands off to the flip.
func show_check(reveal: Dictionary, local_pick: int = -1, draw_first: bool = false) -> void:
	set_check_available(false)
	_stop_last_light()
	var flip := _show_reveal(reveal, local_pick, draw_first)
	if flip != null:
		await flip.finished


## Where the packet, the pile and its count end (global y): free cloth starts below.
func cards_bottom_global() -> float:
	var bottom := global_position.y
	for back: Control in backs.get_children():
		bottom = maxf(bottom, (back.get_global_transform() * Rect2(Vector2.ZERO, back.size)).end.y)
	if pile_label.visible:
		bottom = maxf(bottom, pile_label.get_global_rect().end.y)
	return bottom


func center_global() -> Vector2:
	return backs.get_global_transform() * _center


func prepare_landing(count: int, claim: int = -1) -> Array:
	packet_count = count
	_reveal_key = ""
	_backs_key = ""
	_stop_last_light()
	_clear_verdict()
	_set_flip_focus(Vector2.ZERO, 0.0)
	lift_shadow.hide()
	reveal_slot.hide()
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
			"claim_rank": (back as CardBack).claim_rank, "index_fit": (back as CardBack).index_fit,
			"layout": (back as Control).size})
	return sources


## Length of the «last cards» accent.
func last_light_sec() -> float:
	return last_rise_sec + last_fall_sec


## A single white pulse behind the last cards leaves the fan itself still.
func alarm_packet() -> void:
	_stop_last_light()
	if last_light == null or backs.get_child_count() == 0:
		return
	last_light.set_tint(Color.WHITE)
	last_light.self_modulate.a = 0.0
	last_light.show()
	_last_tween = create_tween().set_trans(Tween.TRANS_SINE)
	_last_tween.tween_property(last_light, "self_modulate:a", last_power, last_rise_sec).set_ease(Tween.EASE_OUT)
	_last_tween.tween_property(last_light, "self_modulate:a", 0.0, last_fall_sec).set_ease(Tween.EASE_IN_OUT)
	_last_tween.tween_callback(_stop_last_light)
	await ev_last_light_done


## Light out at once (a check, a landing packet, a rebuilt cloth); releases whoever awaits it.
func _stop_last_light() -> void:
	var running := _last_tween != null
	if running:
		_last_tween.kill()
		_last_tween = null
	if last_light != null:
		last_light.self_modulate.a = 0.0
		last_light.hide()
	if running:
		ev_last_light_done.emit()


## Clear the light at the handoff to the flight, including on later pile relayouts.
func _depart_reveal() -> void:
	reveal_card.modulate.a = 0.0
	reveal_slot.hide()
	lift_shadow.hide()
	_stop_last_light()
	_clear_verdict()
	_set_flip_focus(Vector2.ZERO, 0.0)


## What leaves the cloth first when the pile is taken: the opened card, then the packet cards. Each
## `depart` hides its piece; the rest of the pile leaves from `pile_view`.
func loose_sources() -> Array:
	var sources: Array = []
	if reveal_slot.visible:
		var face := reveal_card
		sources.append({"rect": TableMotion.card_rect(face), "card": face.card, "source_face": face, "turn": TableMotion.card_turn(face),
			"depart": _depart_reveal})
	if backs.is_visible_in_tree():
		for child in backs.get_children():
			var back := child as CardBack
			if not back.visible:
				continue
			sources.append({"claim_rank": back.claim_rank, "index_fit": back.index_fit, "rect": TableMotion.card_rect(back), "turn": TableMotion.card_turn(back),
				"depart": func() -> void:
					_stop_last_light()
					back.modulate.a = 0.0})
	return sources


## The pile token counts only the cards stacked crosswise under the fan (the transferred packets),
## following the pile as it grows and shrinks.
func _on_pile_count(count: int) -> void:
	pile_label.text = str(count)
	pile_label.visible = count > 0
	pile_label.reset_size()
	_layout_backs()


## Both count tokens are this wide (the table sizes them by its deck card).
func set_count_diameter(diameter: float) -> void:
	if is_equal_approx(diameter, _count_diameter):
		return
	_count_diameter = diameter
	_layout_backs()


## Update input and its light together, including the wait for an intent acknowledgement.
## This does not rebuild cards or disturb an ongoing flight/reveal animation.
## `lit` false = its light rests (the first mission lights something else); `flare` = a hint makes it this bright.
func set_check_available(available: bool, mandatory: bool = false, picking_rank: bool = false, lit: bool = true, flare: float = 0.0) -> void:
	var power := 0.46 if mandatory and available else FeltLight.CARD_POWER
	if _lesson and available:
		power = FeltLight.LESSON_CARD_POWER
	if picking_rank:
		power = 0.25
	check_light.illuminate(maxf(power, flare) if lit and (available or picking_rank) else 0.0)
	for child in backs.get_children():
		var back := child as CardBack
		back.disabled = not available
		back.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND if available else Control.CURSOR_ARROW
		back.rim.visible = available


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
		back.rim.visible = pickable
		back.focus_mode = Control.FOCUS_ALL if pickable else Control.FOCUS_NONE
		if pickable:
			back.ev_picked.connect(func(index: int) -> void: ev_pick.emit(index))
			back.mouse_entered.connect(_on_back_hovered.bind(back))
	_layout_backs()


func _on_back_hovered(back: CardBack) -> void:
	if not back.disabled:
		ev_card_hovered.emit()


## Width of a packet of `count` cards in a club phone slot (as `set_fan_slot` takes it) when no side
## room narrows it (local px).
func fan_width(count: int, slot: Rect2, card_height: float) -> float:
	if fan_config == null or backs == null or not slot.has_area():
		return 0.0
	var fh := maxf(40.0, minf(card_height, slot.size.y))
	var top := maxf(slot.position.y, edge_room)
	return PacketFan.fit(count, slot.size.x / fh, INF, (backs.size.y - edge_room - top) / fh, fan_config).box.x * fh


## Fan box, card height and side room (below 0: `side_room`) of the club room phone layout; an empty
## `slot` gives the layout back to the shares.
func set_fan_slot(slot: Rect2, card_height: float, side: float = -1.0) -> void:
	if slot.is_equal_approx(_fan_slot) and is_equal_approx(card_height, _fan_card) and is_equal_approx(side, _fan_side):
		return
	_fan_slot = slot
	_fan_card = card_height
	_fan_side = side
	_layout_backs()


## Height of every card on the cloth: the mock's on a club phone, else what a short packet leaves of
## the board. The packet's size has no say in it.
func _card_height(area: Vector2) -> float:
	if _fan_slot.has_area():
		return maxf(40.0, minf(_fan_card, _fan_slot.size.y))
	var free := area.y - minf(vertical_room_max, area.y * vertical_room_share)
	return maxf(40.0, minf(back_size.y, free / PacketFan.natural_height(fan_config.column_cards, fan_config)))


## Lays the packet out as a fan of one to three rows, then the earlier packets and the pile count
## around it.
func _layout_backs() -> void:
	if backs == null or fan_config == null:
		return
	var cards := backs.get_children()
	var n := cards.size()
	var area := backs.size
	_fh = _card_height(area)
	var k := _fh / back_size.y
	ev_card_size_changed.emit(back_size * k)
	var pile_card := back_size * k * pile_scale
	var top := maxf(_fan_slot.position.y, edge_room)
	var foot := area.y - edge_room
	var column := _fan_slot.size.x if _fan_slot.has_area() else area.x * column_share
	var side := _fan_side if _fan_slot.has_area() and _fan_side >= 0.0 else side_room
	var fan := PacketFan.fit(n, column / _fh, (area.x - 2.0 * side) / _fh, (foot - top) / _fh, fan_config)
	_box = fan.box * _fh
	_center = _fan_slot.get_center() if _fan_slot.has_area() else Vector2(area.x * 0.5, area.y * fan_y)
	# A tall packet moves up for the pile under it, but never over the rail. Packets up to a short fan,
	# an empty cloth too, share one middle: the board does not twitch as they come and go.
	var peek := pile_card.x * pile_peek + _count_diameter * 0.5
	var tall := maxf(_box.y, PacketFan.natural_height(fan_config.column_cards, fan_config) * _fh)
	_center.y = maxf(minf(_center.y, foot - peek - tall * 0.5), top + tall * 0.5)
	var bounds := Rect2()
	var pivot := _center + Vector2(0, fan.middle * _fh)
	var i := 0
	for row in fan.counts.size():
		for j in fan.counts[row]:
			if i >= n:
				break
			var back := cards[i] as Control
			back.size = back_size
			back.pivot_offset = Vector2(back_size.x * 0.5, fan.reach * back_size.y)
			back.scale = Vector2(k, k)
			back.position = pivot + Vector2(0, row * fan.step * _fh) - back.pivot_offset
			back.rotation = fan.angle(j, fan.counts[row])
			(back as CardBack).fit_index(fan.index_fit)
			var rect := back.get_global_transform() * Rect2(Vector2.ZERO, back.size)
			bounds = bounds.merge(rect) if i > 0 else rect
			i += 1
	if n > 0:
		check_light.fit_cards(bounds, _fh)
		if last_light != null:
			last_light.fit_cards(bounds, _fh)
	# The earlier packets lie crosswise under the fan, their bottom card peeking out below it.
	var fan_bottom := _center.y + _box.y * 0.5
	pile_view.place(Vector2(_center.x, minf(fan_bottom + pile_card.x * (pile_peek - 0.5), foot - pile_card.x * 0.5)), pile_card)
	_place_count(area, fan_bottom)
	# The front and the public claim share one pivot, even across a resize.
	var face := back_size * k
	# The face scene's own minimum would swell a small card past its neighbours (as `back` above).
	reveal_card.custom_minimum_size = Vector2.ZERO
	reveal_card.size = face
	reveal_slot.position = _center - face * 0.5
	reveal_slot.size = face
	reveal_slot.pivot_offset = face * 0.5
	reveal_back.size = back_size
	reveal_back.scale = Vector2.ONE * k
	if reveal_slot.visible:
		_layout_reveal_index(k)
		flip_light.fit_cards(Rect2(reveal_slot.global_position, face), face.y)
		_pose_flip(_flip_progress)


## Use the claim's design coordinates so both sides render the same glyphs even at fractional scales.
func _layout_reveal_index(k: float) -> void:
	var claim := reveal_back.claim_index()
	var rank := reveal_card.rank_label
	var inset := 5.0 if rank.text == "10" else 0.0
	rank.add_theme_font_size_override("font_size", claim.get_theme_font_size("font_size"))
	rank.horizontal_alignment = claim.horizontal_alignment
	rank.size = claim.size
	rank.scale = Vector2.ONE * k
	rank.position = (claim.position + Vector2(inset, 0.0)) * k
	var suit := reveal_card.corner_suit
	# Keep the corner suit compact beside the larger table rank.
	var em := rank.get_theme_font_size("font_size") * k
	suit.size = Vector2.ONE * em * 0.5
	suit.position = rank.position + Vector2((rank.size.x * k - suit.size.x) * 0.5, em * 1.29)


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


## The server supplies the index to every seat. Older servers only tell us the face.
func _show_reveal(reveal: Dictionary, local_pick: int = -1, draw_first: bool = false) -> Tween:
	var count := backs.get_child_count()
	var key := "%d:%d" % [int(reveal.get("card", 0)), int(reveal.get("count", 0))]
	# A new snapshot can have the same face and pile size but a different checked slot.
	# Preserve the local pick on repeat renders from older servers without an index.
	var fresh := key != _reveal_key or int(reveal.get("pick", _opened)) != _opened
	if fresh:
		_reveal_key = key
		_draw_first = draw_first
		var fallback := local_pick if local_pick >= 0 else count >> 1
		_opened = int(reveal.get("pick", fallback))
		_flip_progress = 0.0
		_clear_verdict()
	_opened = clampi(_opened, 0, count - 1) if count else -1
	for i in count:
		backs.get_child(i).visible = i != _opened
	reveal_back.claim_rank = int(reveal.get("rank", -1))
	if _opened >= 0:
		reveal_back.claim_rank = (backs.get_child(_opened) as CardBack).claim_rank
	reveal_card.card = int(reveal.get("card", 0))
	reveal_card.modulate.a = 1.0
	reveal_slot.show()
	_layout_backs()
	if not fresh:
		return null
	var tween := create_tween()
	# Observers follow the checker. Our own claim succeeds if the checker takes the pile.
	var loser := int(reveal.get("loser", -1))
	var success := not bool(reveal.get("truth", false))
	if _local_seat >= 0 and loser >= 0 and (loser == _local_seat or _claimant == _local_seat):
		success = loser != _local_seat
	if _draw_first:
		ev_card_drawn.emit()
		tween.tween_method(_pose_flip, 0.0, 0.15, draw_sec).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
		tween.tween_interval(suspense_sec)
		tween.tween_method(_pose_flip, 0.15, 0.5, flip_sec * 0.35)
	else:
		tween.tween_method(_pose_flip, 0.0, 0.5, flip_sec * 0.5)
	tween.tween_callback(func() -> void:
		if not reveal_slot.visible:
			return
		ev_card_flipped.emit()
		_start_verdict(success)
		ev_face_showing.emit(loser))
	tween.tween_method(_pose_flip, 0.5, 1.0, flip_sec * 0.5)
	tween.tween_callback(func() -> void:
		if not reveal_slot.visible:
			return
		ev_verdict.emit(success))
	return tween


## Lift along a shallow arc, change faces edge-on, then settle into the original gap.
func _pose_flip(t: float) -> void:
	if not reveal_slot.visible:
		return
	_flip_progress = t
	var start := _center
	var angle := 0.0
	var fit := 1.0
	if _opened >= 0 and _opened < backs.get_child_count():
		var back := backs.get_child(_opened) as CardBack
		start = back.get_transform() * (back.size * 0.5)
		angle = back.rotation
		fit = back.index_fit
	# The lifted card leaves a dense fan with the rank corner it had there and grows it back as it rises.
	reveal_back.fit_index(lerpf(fit, 1.0, smoothstep(0.0, 0.5, t)))
	var rise := sin(PI * t)
	if _draw_first and t < 0.5:
		# Pull most of the way up while still full-width, then float into the turn.
		rise = 0.85 * minf(t / 0.15, 1.0) + 0.15 * smoothstep(0.15, 0.5, t)
	var turn := smoothstep(0.15, 0.85, t)
	var half := reveal_slot.size * 0.5
	var end := start.lerp(_center, 0.18)
	end.y = maxf(half.y, end.y - half.y * 0.12)
	var at := start.lerp(end, smoothstep(0.0, 1.0, t))
	at.y -= minf(half.y * 0.38, maxf(0.0, start.y - half.y)) * rise
	reveal_slot.position = at - half
	reveal_slot.rotation = angle * (1.0 - smoothstep(0.0, 0.8, t)) - 0.055 * rise
	# Only the turn squeezes the width: the card keeps the size of the packet's other cards.
	reveal_slot.scale = Vector2(maxf(0.022, absf(cos(PI * turn))), 1.0)
	# The table brightens as the card settles. Its halo stays until departure.
	var focus := smoothstep(0.0, 0.36, t)
	if _draw_first:
		focus = smoothstep(0.0, 0.2, t)
	_set_flip_focus(at, focus, focus * (1.0 - smoothstep(0.64, 1.0, t)))
	lift_shadow.visible = t > 0.0 and t < 1.0
	lift_shadow.size = reveal_slot.size
	lift_shadow.pivot_offset = half
	lift_shadow.rotation = reveal_slot.rotation
	lift_shadow.position = at - half + Vector2(-0.09, 0.36) * half.y * rise
	lift_shadow.scale = Vector2(0.45 + 0.5 * absf(cos(PI * turn)), 0.93)
	lift_shadow.modulate.a = 0.68 * rise
	reveal_back.visible = t < 0.5
	reveal_card.visible = not reveal_back.visible
	var shade := 1.0 + 0.065 * smoothstep(0.5, 0.85, t) - 0.24 * pow(sin(PI * turn), 2)
	reveal_slot.modulate = Color(shade, shade, shade)


## The face has shown: the halo turns from neutral white to the verdict.
func _start_verdict(success: bool) -> void:
	_verdict_success = success
	if _verdict_tween != null:
		_verdict_tween.kill()
	_verdict_tween = create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_verdict_tween.tween_method(_set_verdict_mix, _verdict_mix, 1.0, verdict_sec)


## Back to the neutral white light (a new check, the card leaves, the cloth is rebuilt).
func _clear_verdict() -> void:
	if _verdict_tween != null:
		_verdict_tween.kill()
		_verdict_tween = null
	_set_verdict_mix(0.0)


func _set_verdict_mix(mix: float) -> void:
	_verdict_mix = mix
	_apply_verdict_light()


## Colour and brightness of the halo for the current mix; both verdicts brighten the neutral light.
func _apply_verdict_light() -> void:
	var target := success_color if _verdict_success else loss_color
	flip_light.set_tint(Color.WHITE.lerp(target, _verdict_mix))
	var boost := lerpf(1.0, success_boost if _verdict_success else loss_boost, _verdict_mix)
	flip_light.self_modulate.a = _flip_strength * FeltLight.CARD_POWER * boost


func _set_flip_focus(at: Vector2, strength: float, dim: float = 0.0) -> void:
	_flip_strength = strength
	var active := strength > 0.0
	flip_dim.visible = dim > 0.0
	flip_light.visible = active
	reveal_slot.z_index = flip_dim.z_index if active else 0
	if not active:
		return
	var screen := get_global_transform_with_canvas().affine_inverse() * get_viewport_rect()
	flip_dim.position = screen.position
	flip_dim.size = screen.size
	flip_dim.modulate.a = dim
	flip_light.position = at - flip_light.size * 0.5
	_apply_verdict_light()
