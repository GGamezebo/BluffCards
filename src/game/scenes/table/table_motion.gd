class_name TableMotion
extends Control

## Flight layer over the table (concept/art-direction «При раздаче и доборе»): cards fly from one
## place to another along an arc — packets to the pile, the pile to its new owner, the deck to the
## players; tokens mark the check and pass the turn. Await `fly_packet`/`fly`, or the tween of `fly_cards`.
## Every flight reports when it lifts off and touches down (sounds): `kind` names the batch, `index`
## of `count` = the card's place in it.

signal ev_card_left(kind: StringName, index: int, count: int)
signal ev_card_landed(kind: StringName, index: int, count: int)
signal ev_token_left(kind: StringName)
signal ev_token_landed(kind: StringName)

## Kinds of card flights: the packet just played, the old packet going onto the pile, the deck and
## the pile towards an opponent or into the own hand.
const PLAY := &"play"
const STACK := &"stack"
const DRAW := &"draw"
const DRAW_OWN := &"draw_own"
const COLLECT := &"collect"
const COLLECT_OWN := &"collect_own"

@export var token_scene: PackedScene
@export var flying_card_scene: PackedScene = preload("res://src/game/scenes/table/flying_card.tscn")
## Back of the deck in play (set by the table); empty keeps the cards' own art.
var back_texture: Texture2D
@export_group("Packet flight")
@export var play_sec: float = 0.76
@export var stagger_sec: float = 0.055
## A big packet leaves within this time, however many cards it has.
@export var packet_span_sec: float = 0.6
@export var lift_px: float = 100.0
@export var lift_scale: float = 1.18
@export var stack_sec: float = 0.54
## A landing flight's shadow fades out over this share of its way, ending as the resting card shows.
@export var shadow_fade: float = 0.14
## The outgoing packet lands on the pile card after card this far apart (the pile's count ticks up
## with each), all within `stack_span_sec`.
@export var stack_stagger_sec: float = 0.14
@export var stack_span_sec: float = 0.5
## The outgoing packet's claim cards turn over to backs from this share of their way to the pile.
@export_range(0.0, 0.9) var stack_flip_from: float = 0.15
@export_group("Own packet shuffle")
## Leave enough time to read the final order before covering the cards.
@export var shuffle_sec: float = 1.20
@export var shuffle_span_sec: float = 0.09
const FAN_READY := 0.54
const TURN_START := 0.73
const SET_DOWN := 0.98
@export_group("Hand flights")
## Deck → a player: flight time of one card.
@export var deal_sec: float = 0.56
## Deck → a player: gap between departures (also the hand-off to the next player).
@export var deal_stagger_sec: float = 0.07
## Deck → a player: arc height.
@export var deal_lift_px: float = 56.0
## Pile → its new owner: flight time of one card.
@export var collect_sec: float = 0.66
## A big pile leaves within this time, however many cards it has.
@export var collect_span_sec: float = 0.75
## Pile → its new owner: arc height.
@export var collect_lift_px: float = 90.0
## Cards in the air towards an opponent's stack; their counter takes the rest.
@export var max_flying: int = 10
## Cards landing narrower than this keep their departure layout and shrink (a seat's stack).
@export var min_layout_width: float = 60.0
## A look-matched card hands over to its resting place (in one frame) at this point of the flight;
## other landings at 0.86.
@export var match_handover: float = 0.94
## A flight touches down for the ear (`ev_card_landed`) at this share of its way: the eased end of the
## arc already looks like rest, and the sound needs a moment to come out.
@export_range(0.5, 1.0) var touch_at: float = 0.8
@export_group("Other flights")
@export var card_sec: float = 0.7
## Give the player time to follow each recipient during the deal and refill.
@export var draw_sec: float = 0.85
@export var turn_sec: float = 0.5
@export var arc_px: float = 34.0
## Colors per token kind.
@export var colors: Dictionary = {
	"play": Color("#f58142"), "collect": Color("#f58142"), "draw": Color("#f58142"),
	"four": Color("#fff3da"), "reveal": Color("#fff3da"), "turn": Color("#ffd675"),
}


## Land on the actual table controls, retaining them until the next server render.
## Only local-hand sources may carry a private card id; a source `depart` runs as its card lifts off.
func fly_packet(sources: Array, targets: Array, outgoing: Array = [], pile: Control = null, stored_count: int = 0, stack_layer: Control = null) -> void:
	if targets.is_empty() or sources.is_empty():
		return
	var tween := create_tween().set_parallel(true)
	if pile != null and not outgoing.is_empty():
		_stack_packet(tween, outgoing, pile, stored_count, stack_layer if stack_layer != null else self)
	var flights: Array = []
	var shuffle := _own_fan(sources, targets.size())
	var gap := spacing(targets.size(), 0.024, shuffle_span_sec) if shuffle else spacing(targets.size(), stagger_sec, packet_span_sec)
	for i in targets.size():
		var source: Dictionary = sources[mini(i, sources.size() - 1)]
		var flight := {"from": source["rect"], "target": targets[i], "delay": i * gap, "turn": float(source.get("turn", 0.0))}
		if shuffle:
			flight["shuffle"] = true
		if targets[i] is CardBack:
			flight["claim_rank"] = (targets[i] as CardBack).claim_rank
			flight["index_fit"] = (targets[i] as CardBack).index_fit
		if source.has("card"):
			flight["card"] = int(source["card"])
			flight["source_face"] = source.get("source_face")
			flight["face_from"] = true
		if source.has("depart") and i < sources.size():
			flight["depart"] = source["depart"]
		flights.append(flight)
	# Extend the readable part only, keeping the crossing and turn at the same speed.
	var read_sec := 0.24 * smoothstep(5.0, 20.0, float(targets.size())) if shuffle else 0.0
	_add_flights(tween, flights, shuffle_sec + read_sec if shuffle else play_sec, lift_px, "packet_flight", PLAY)
	await tween.finished


func _own_fan(sources: Array, count: int) -> bool:
	return count > 1 and sources.size() == count and sources.all(func(source: Dictionary) -> bool: return source.has("card"))


## Cards travel rect → rect on one timeline; returns its tween (null for no flights), so the caller
## may await it or start the next batch meanwhile. Flight keys:
## `from` Rect2/Callable (read once at lift-off) · `to` Rect2/Callable (followed) or `target` Control
## (faded in at contact) · `card` id with `face_from`/`face_to` (the card turns over on the way) ·
## `turn` start rotation · `delay` · `depart`/`land` callbacks that hand counters over ·
## `match` copies a CardFace target's look and hands over in a blink (no grey crossfade).
## `kind` names the batch in `ev_card_left` / `ev_card_landed`.
func fly_cards(flights: Array, sec: float, lift: float, kind: StringName) -> Tween:
	if flights.is_empty():
		return null
	var tween := create_tween().set_parallel(true)
	_add_flights(tween, flights, sec, lift, "card_flight", kind)
	return tween


## A card control as the flights see it: an upright rect around its centre (scale applied), whatever
## its pivot and tilt (fan cards turn around a point under them).
static func card_rect(card: Control) -> Rect2:
	var xform := card.get_global_transform()
	var scaled := card.size * xform.get_scale()
	return Rect2(xform * (card.size * 0.5) - scaled * 0.5, scaled)


## Tilt of a card control on screen.
static func card_turn(card: Control) -> float:
	return card.get_global_transform().get_rotation()


## Spacing that keeps `count` departures within `span` seconds.
func spacing(count: int, base: float, span: float) -> float:
	return minf(base, span / maxf(1.0, count - 1.0))


func _add_flights(tween: Tween, flights: Array, sec: float, lift: float, meta: String, kind: StringName) -> void:
	for i in flights.size():
		var f: Dictionary = flights[i]
		var node := flying_card_scene.instantiate() as Control
		add_child(node)
		node.set_meta(meta, true)
		# The checked card leads the pile and stays above its neighbours in flight.
		if kind == COLLECT_OWN and f.get("source_face") is CardFace:
			node.z_index = 1
		node.visible = false
		var face := node.get_node("Card/Face") as CardFace
		var back := node.get_node("Card/Back") as CardBack
		back.claim_rank = int(f.get("claim_rank", -1))
		back.fit_index(float(f.get("index_fit", 1.0)))
		if back_texture != null:
			back.back_texture = back_texture
		if int(f.get("card", -1)) >= 0:
			face.card = int(f["card"])
		if bool(f.get("match", false)) and f.get("target") is CardFace:
			face.match_look(f["target"])
		elif f.get("source_face") is CardFace:
			var original := f["source_face"] as CardFace
			face.match_look(original)
			face.rank_label.scale = original.rank_label.scale
			face.paper.material = original.paper.material
			face.selected_frame.visible = original.selected_frame.visible
		var delay := float(f.get("delay", 0.0))
		var extra := sec - shuffle_sec if f.has("shuffle") else 0.0
		tween.tween_method(func(t: float) -> void:
			if not node.visible:
				node.visible = true
				f["start"] = _resolve(f["from"])
				if f.has("depart"):
					(f["depart"] as Callable).call()
				ev_card_left.emit(kind, i, flights.size())
			if extra > 0.0:
				var elapsed := t * sec
				var stretch := smoothstep(FAN_READY * shuffle_sec, TURN_START * shuffle_sec + extra, elapsed)
				t = (elapsed - extra * stretch) / shuffle_sec
			_pose(node, f, i, t, lift)
			if t >= (0.95 if f.has("shuffle") else touch_at) and not f.has("touched"):
				f["touched"] = true
				ev_card_landed.emit(kind, i, flights.size())
		, 0.0, 1.0, sec).set_delay(delay)
		tween.tween_callback(func() -> void:
			var target: Variant = f.get("target")
			if is_instance_valid(target):
				(target as Control).modulate.a = 1.0
			if f.has("land"):
				(f["land"] as Callable).call()
			node.queue_free()
		).set_delay(delay + sec)


## Added to the same parallel timeline as the incoming cards, behind them.
## The outgoing packet flies down onto the pile in `layer` (under the new fan, over the pile), card
## after card; each landed card hands over to the pile at once (its count ticks up), so nothing of
## the old packet stays over the new one.
func _stack_packet(tween: Tween, outgoing: Array, pile: Control, stored_count: int, layer: Control) -> void:
	var gap := spacing(outgoing.size(), stack_stagger_sec, stack_span_sec)
	var base := mini(int(pile.get("card_count")), stored_count)
	for i in outgoing.size():
		var flight := flying_card_scene.instantiate() as Control
		layer.add_child(flight)
		flight.set_meta("stack_flight", true)
		flight.visible = false
		var back := flight.get_node("Card/Back") as CardBack
		if back_texture != null:
			back.back_texture = back_texture
		# Leaves as it lay (a claim card) and turns over on the way: the pile lies as backs.
		var claim := int(outgoing[i].get("claim_rank", -1))
		back.claim_rank = claim
		back.fit_index(float(outgoing[i].get("index_fit", 1.0)))
		var start: Rect2 = outgoing[i]["rect"]
		var start_turn := float(outgoing[i].get("turn", 0.0))
		var delay := i * gap
		var pose := func(t: float) -> void:
			var progress := smoothstep(0.0, 1.0, t)
			var inverse := layer.get_global_transform().affine_inverse()
			var end: Vector2 = inverse * pile.top_center_global()
			var center := (inverse * start.get_center()).lerp(end, progress)
			center.y -= sin(t * PI) * 18.0
			var final_size: Vector2 = pile.card_size
			# Laid out at the fan card's own size and scaled, so its claim corners read as they did.
			var layout: Vector2 = outgoing[i].get("layout", final_size)
			flight.size = layout
			flight.position = center - layout * 0.5
			var card := flight.get_node("Card") as Control
			card.size = layout
			card.pivot_offset = layout * 0.5
			card.rotation = lerpf(start_turn, float(pile.get("rest_turn")), progress)
			card.scale = start.size.lerp(final_size, progress) / layout
			if claim >= 0:
				var flip := clampf((t - stack_flip_from) / (1.0 - stack_flip_from), 0.0, 1.0)
				var side := claim if flip < 0.5 else -1
				if back.claim_rank != side:
					back.claim_rank = side
				card.scale.x *= maxf(0.035, absf(cos(flip * PI)))
			flight.get_node("Card/Face").hide()
			back.show()
			var shadow := flight.get_node("Shadow") as Control
			shadow.size = layout
			shadow.pivot_offset = layout * 0.5
			shadow.rotation = card.rotation
			shadow.scale = card.scale
			shadow.position = Vector2(3, 4 + sin(t * PI) * 8)
			shadow.modulate.a = 1.0 - progress
			if t >= touch_at and not flight.has_meta("touched"):
				flight.set_meta("touched", true)
				ev_card_landed.emit(STACK, i, outgoing.size())
		# The outgoing packet is already gone from the cloth: its stand-ins lie in its place at once.
		pose.call(0.0)
		flight.visible = true
		tween.tween_method(pose, 0.0, 1.0, stack_sec).set_delay(delay)
		# Landed: the pile takes the card (2 → 3, 4, 5 in the rhythm of the landings), the stand-in goes.
		var landed := base + roundi(float(i + 1) * (stored_count - base) / outgoing.size())
		tween.tween_callback(func() -> void:
			pile.set("card_count", maxi(int(pile.get("card_count")), landed))
			flight.queue_free()
		).set_delay(delay + stack_sec)
	tween.tween_callback(func() -> void: pile.set("card_count", stored_count)).set_delay(stack_sec + (outgoing.size() - 1) * gap)


func _pose(node: Control, f: Dictionary, index: int, t: float, lift: float) -> void:
	var start: Rect2 = f["start"]
	var target: Variant = f.get("target")
	var has_target := is_instance_valid(target)
	var end: Rect2 = card_rect(target as Control) if has_target else _resolve(f.get("to", start))
	# A fan card on the cloth lies tilted: the flight turns into its tilt on the way down.
	var end_turn := card_turn(target as Control) if has_target else 0.0
	var travel := smoothstep(0.0, 0.86, t)
	var height := sin(PI * clampf(t / 0.86, 0.0, 1.0))
	var inverse := get_global_transform().affine_inverse()
	var departure := inverse * start.get_center()
	var arrival := inverse * end.get_center()
	var shuffle := f.has("shuffle")
	var direction := -1.0 if index % 2 == 0 else 1.0
	var center := departure.lerp(arrival, travel)
	var tilt := direction * 0.14 * height
	if shuffle:
		# One continuous lateral move. Only cards whose order changed cross each other.
		# Different heights separate their faces at the crossing without a sideways return.
		travel = smoothstep(0.08, FAN_READY, t)
		var rise := smoothstep(0.0, FAN_READY, t)
		var arc := sin(PI * rise)
		var hover := rise * (1.0 - smoothstep(FAN_READY, SET_DOWN, t))
		center.x = lerpf(departure.x, arrival.x, travel)
		center.y = lerpf(departure.y, arrival.y, rise) - end.size.y * (arc * (0.36 + direction * 0.18) + hover * 0.13)
		height = arc + hover * 0.22
		tilt = clampf((arrival.x - departure.x) / maxf(end.size.x, 1.0), -1.0, 1.0) * arc * 0.16
	else:
		center.y -= height * lift
	# The card is laid out once and scaled: at the resting control's own size when it lands on one (a
	# fan card is drawn at its design size and scaled, so its claim corners and «?» match the flight's
	# and nothing jumps at the handover), else at its landing size (its departure size for a tiny one).
	var end_size := end.size if end.size.x >= min_layout_width else start.size
	if has_target and (target as Control).size.x > 0.0:
		end_size = (target as Control).size
	# A played card changes layout at the edge-on frame, when its face is hidden.
	var original := f.get("source_face") as CardFace
	if is_instance_valid(original) and not bool(f.get("face_to", false)) and t < ((TURN_START + SET_DOWN) * 0.5 if shuffle else 0.26):
		end_size = original.size
	var card_size := start.size.lerp(end.size, travel)
	card_size *= 1.0 + (lift_scale - 1.0) * height
	node.position = center - end_size * 0.5
	node.size = end_size
	var card := node.get_node("Card") as Control
	var face := card.get_node("Face") as CardFace
	var back := card.get_node("Back") as Control
	var shadow := node.get_node("Shadow") as Control
	card.size = end_size
	card.pivot_offset = end_size * 0.5
	# A known card turns over where its side changes: early when hiding, late when opening.
	var face_from := bool(f.get("face_from", false))
	var face_to := bool(f.get("face_to", false))
	var showing := face_from
	var turn_width := 1.0
	if face_from != face_to:
		var flip := clampf(t / 0.52, 0.0, 1.0) if face_from else clampf((t - 0.3) / 0.5, 0.0, 1.0)
		if shuffle:
			flip = clampf((t - TURN_START) / (SET_DOWN - TURN_START), 0.0, 1.0)
		showing = face_from if flip < 0.5 else face_to
		turn_width = maxf(0.035, absf(cos(flip * PI)))
	face.visible = showing
	back.visible = not showing
	if showing and is_instance_valid(original) and target is CardFace:
		face.blend_to_hand(original, target, travel)
	card.scale = card_size / end_size * Vector2(turn_width, 1.0 - height * 0.09)
	card.rotation = lerpf(float(f.get("turn", 0.0)), end_turn, travel) + tilt
	# Shadow separates from the airborne card and tightens at contact.
	shadow.size = end_size
	shadow.pivot_offset = end_size * 0.5
	shadow.position = Vector2(4, 5 + height * 34)
	shadow.scale = card_size / end_size * (1.0 + height * 0.08)
	shadow.rotation = card.rotation
	var handover := match_handover if bool(f.get("match", false)) else 0.86
	# The flight's shadow is gone by the handover: left over the landed card it would veil it grey.
	if shuffle:
		handover = SET_DOWN
		shadow.scale.x *= turn_width
	var shadow_off := smoothstep(handover - shadow_fade, handover, t) if has_target else smoothstep(0.86, 1.0, t)
	shadow.modulate.a = (1.0 - height * 0.5) * (1.0 - shadow_off)
	if has_target:
		# Hand over in one frame: from `handover` on the flight lies exactly on the resting control (its
		# layout size, place and tilt), so the swap shows no seam. A crossfade would grey both cards:
		# modulate alpha fades each part on its own, so a half-clear card shows its own drop shadow
		# through its paper.
		var landed := t >= handover
		(target as Control).modulate.a = 1.0 if landed else 0.0
		card.modulate.a = 0.0 if landed else 1.0


func _resolve(value: Variant) -> Rect2:
	if value is Rect2:
		return value
	if value is Callable:
		return (value as Callable).call()
	if value is Control and is_instance_valid(value):
		return card_rect(value as Control)
	return Rect2()


func fly(from: Vector2, to: Vector2, text: String, kind: String) -> void:
	var token := token_scene.instantiate() as Control
	add_child(token)
	var label := token.get_node("Label") as Label
	label.text = text
	token.self_modulate = colors.get(kind, Color.WHITE)
	if kind in ["play", "collect", "draw"]:
		token.custom_minimum_size = Vector2(80, 114)
		var art := TextureRect.new()
		art.texture = back_texture if back_texture != null else preload("res://assets/art/noir/backs/classic_green.png")
		art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		art.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		art.mouse_filter = Control.MOUSE_FILTER_IGNORE
		token.add_child(art)
		token.move_child(art, 0)
		token.self_modulate = Color.WHITE
		label.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
		label.add_theme_color_override("font_color", Color.WHITE)
		label.add_theme_color_override("font_shadow_color", Color("#38291e"))
		label.add_theme_constant_override("shadow_offset_y", 2)
	token.reset_size()
	var half := token.size * 0.5
	var start := from - global_position - half
	var finish := to - global_position - half
	token.position = start
	token.rotation = -0.2
	var seconds := turn_sec if kind == "turn" else card_sec
	if kind == "draw":
		seconds = draw_sec
	ev_token_left.emit(StringName(kind))
	var tween := create_tween()
	tween.tween_method(func(t: float) -> void:
		var p := start.lerp(finish, t)
		p.y -= sin(t * PI) * arc_px
		token.position = p
		token.rotation = lerpf(-0.2, 0.0, t)
	, 0.0, 1.0, seconds).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	await tween.finished
	ev_token_landed.emit(StringName(kind))
	token.queue_free()


## Shakes `node` around its rest place; a shake over a running one restarts it from the same rest
## place, so overlapping shakes never leave the node off its spot.
func shake(node: Control, strength: float = 10.0) -> void:
	var running: Tween = node.get_meta(&"shake_tween") if node.has_meta(&"shake_tween") else null
	if running != null and running.is_valid():
		running.kill()
		node.position = node.get_meta(&"shake_rest")
	var origin := node.position
	node.set_meta(&"shake_rest", origin)
	var tween := create_tween()
	node.set_meta(&"shake_tween", tween)
	for i in 6:
		tween.tween_property(node, "position", origin + Vector2(randf_range(-strength, strength), randf_range(-strength * 0.4, strength * 0.4)), 0.04)
	tween.tween_property(node, "position", origin, 0.05)
