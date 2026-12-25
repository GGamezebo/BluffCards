class_name FourBurst
extends Control

## «Четвёрка» for everybody at the table: the screen dims and a white spotlight finds the player
## who collected it; the four cards fly in from there and open in a fan on a soft white light (the
## light of an available action), fold, and fly into their rank on the table's rank strip under a
## second spotlight; at the same time a red «−1» leaves the stack for the player's minus badge, and
## the player's light turns claret. No words: the «−1» is the only mark. Await `play`; the places
## come from the table.

## The source stays visible until its flying card takes over.
signal ev_card_departed(index: int)
## Card `index` of the four arrives in the fan.
signal ev_card_gathered(index: int)
## The fan is about to stand open.
signal ev_opened
## The fan starts to fold into a stack.
signal ev_folded
## The stack lifts off towards its rank (and the «−1» towards the player).
signal ev_left
## The stack has gone into its rank: the table closes the rank from now on.
signal ev_stored
## The «−1» has reached the player's minus badge: the badge shows the new count from now on.
signal ev_penalty

@export_group("Nodes")
## Full-screen dimmer with two spotlights (`core/shaders/spotlight_dim.gdshader`): a clear hole over
## the player and one over the rank the four goes into, each with a soft halo of light round it.
@export var dim: ColorRect
## Short white shaft falling on the player (`Polygon2D`, vertices: top left, top right, bottom
## right, bottom left; its vertex colours fade it towards the top).
@export var beam: Polygon2D
## Soft white light under the open fan (the action light's texture).
@export var glow: Control
## Origin of the fan; holds the four card nodes (flying_card.tscn: Shadow, Card/Face, Card/Back).
@export var fan: Control
## The «−1» that flies to the player.
@export var minus: Control
## Claret ring flashing round the player as the «−1» lands.
@export var ring: Control

@export_group("Fan")
## One card of the fan.
@export var card_size := Vector2(150, 214)
## Distance between neighbouring cards of the fan.
@export var fan_step_px: float = 116.0
## Tilt between neighbouring cards (radians).
@export var fan_tilt: float = 0.17
## Outer cards sit lower by this × (distance from the middle)².
@export var fan_drop_px: float = 14.0
## Folded stack: each upper card shifts by this.
@export var stack_step := Vector2(3, -4)
## Folded stack scale.
@export var fold_scale: float = 0.92
## Arc height on the way into the rank.
@export var leave_arc_px: float = 70.0
## Extra size of a card at the top of its flight in.
@export var gather_grow: float = 0.12

@export_group("Light")
## Dimming of the screen (alpha of `dim`'s colour is set in the scene; this scales it).
@export_range(0.0, 1.0) var dim_power: float = 1.0
## Hole over the player, × the half-size of the player's rect.
@export var seat_hole_span: float = 1.45
## Light colour of the spotlights (the action light's white).
@export var light_color: Color = Color(1, 0.98, 0.94)
## Strength of the player's halo while everybody looks at them, while the fan holds the eye,
## and once the penalty lands.
@export_range(0.0, 1.0) var seat_power: float = 0.62
@export_range(0.0, 1.0) var seat_rest_power: float = 0.3
@export_range(0.0, 1.0) var seat_penalty_power: float = 0.45
## Length of the light shaft above the player.
@export var beam_length: float = 380.0
## Width of the shaft at its top, and at the player × the player's half-width.
@export var beam_top_half: float = 26.0
@export var beam_spread: float = 1.05
## Hole over the rank the four goes into, its halo's strength.
@export var rank_hole_px: float = 46.0
@export_range(0.0, 1.0) var rank_power: float = 0.55
## The penalty's colour (the minus badge's claret, a touch brighter to read as light).
@export var penalty_color: Color = Color(0.86, 0.2, 0.2)

## A card reaches its rank this small (× the fan card).
@export_range(0.05, 1.0) var rank_card_scale: float = 0.22

@export_group("Penalty")
## The «−1» pops up over the stack this big, and lands at the badge's own size.
@export var minus_pop_scale: float = 1.7
## Arc height of the «−1» on its way to the player.
@export var minus_arc_px: float = 90.0
## The ring sits this far outside the player's rect.
@export var ring_grow: float = 8.0

@export_group("Timing")
## Screen dims and the spotlight finds the player before the cards fly.
@export var dim_sec: float = 0.35
## Flight of one card into the fan.
@export var gather_sec: float = 0.62
@export var gather_stagger_sec: float = 0.09
## A card has arrived for the ear (`ev_card_gathered`) at this share of its eased flight.
@export_range(0.5, 1.0) var gather_touch_at: float = 0.82
@export var gather_lift_px: float = 70.0
## Spin of a card on its way in (radians at the top of the arc).
@export var gather_spin: float = 0.7
## `ev_opened` comes this long before the last card lands.
@export var open_lead_sec: float = 0.2
## Everybody looks at the open fan.
@export var hold_sec: float = 1.0
@export var fold_sec: float = 0.36
## The spotlight on the rank opens while the fan folds.
@export var rank_light_sec: float = 0.3
## Flight of the stack into its rank.
@export var leave_sec: float = 0.6
@export var leave_stagger_sec: float = 0.05
## Pop of the «−1» over the stack as it lifts off, then its flight to the player.
@export var minus_pop_sec: float = 0.16
@export var minus_fly_sec: float = 0.55
## The red light stays on the player, then everything clears.
@export var penalty_hold_sec: float = 0.55
@export var clear_sec: float = 0.35

var _cards: Array[Control] = []
var _material: ShaderMaterial
var _hole_a := Vector3.ZERO
var _hole_b := Vector3.ZERO
var _light_a := Color(1, 1, 1, 0)
var _light_b := Color(1, 1, 1, 0)
## Back of the deck in play (set by the table): the four show it while they turn over.
var back_texture: Texture2D:
	set(value):
		back_texture = value
		for node in fan.get_children():
			(node.get_node("Card/Back") as CardBack).back_texture = value


func _ready() -> void:
	for child in fan.get_children():
		_cards.append(child as Control)
	_material = dim.material as ShaderMaterial
	hide()


## `sources` = global rects the cards start from (their places in the player's hand or stack);
## `faces_up` when they already show their faces there. `target` = global rect of the player who
## collected the four (portrait, or the own cards plate); `minus_rect` = global rect of that player's
## minus badge, where the «−1» lands.
## `rank_point` = global centre of the rank the four goes into (the table's rank strip).
func play(cards: Array, sources: Array, faces_up: bool, rank_point: Vector2, target: Rect2, minus_rect: Rect2, speed: float = 1.0) -> void:
	var to_local := get_global_transform().affine_inverse()
	var local_scale := to_local.get_scale()
	var spot := Rect2(to_local * target.position, target.size * local_scale)
	var badge := Rect2(to_local * minus_rect.position, minus_rect.size * local_scale)
	_reset()
	show()
	var to_fan := fan.get_global_transform().affine_inverse()
	var starts: Array[Rect2] = []
	for i in _cards.size():
		var node := _cards[i]
		(node.get_node("Card/Face") as CardFace).card = int(cards[mini(i, cards.size() - 1)]) if not cards.is_empty() else 0
		var source: Rect2 = sources[mini(i, sources.size() - 1)] if not sources.is_empty() else target
		starts.append(Rect2(to_fan * source.position, source.size * to_fan.get_scale()))
		node.size = card_size
		node.pivot_offset = card_size * 0.5
		(node.get_node("Card") as Control).size = card_size
		(node.get_node("Shadow") as Control).size = card_size
		node.visible = false
	# 1. The screen dims; a white spotlight finds the player.
	var centre := spot.get_center()
	var reach := maxf(spot.size.x, spot.size.y) * 0.5
	_aim_beam(centre, reach)
	ring.size = spot.size + Vector2.ONE * ring_grow * 2.0
	ring.position = spot.position - Vector2.ONE * ring_grow
	ring.pivot_offset = ring.size * 0.5
	var open := create_tween().set_speed_scale(speed).set_parallel(true).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	open.tween_property(dim, "modulate:a", dim_power, dim_sec)
	open.tween_method(_set_hole_a, Vector3(centre.x, centre.y, 0.0), Vector3(centre.x, centre.y, reach * seat_hole_span), dim_sec)
	open.tween_method(_set_light_a, _with_alpha(light_color, 0.0), _with_alpha(light_color, seat_power), dim_sec)
	open.tween_property(beam, "modulate:a", 1.0, dim_sec)
	await open.finished
	if not is_inside_tree():
		return
	# 2. Gather: the cards fly in and open into a fan over a white light.
	var gather := create_tween().set_speed_scale(speed).set_parallel(true)
	glow.pivot_offset = glow.size * 0.5
	glow.scale = Vector2.ONE * 0.6
	gather.tween_property(glow, "modulate:a", 1.0, gather_sec)
	gather.tween_property(glow, "scale", Vector2.ONE, gather_sec).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	gather.tween_method(_set_light_a, _light_a, _with_alpha(light_color, seat_rest_power), gather_sec * 1.5)
	gather.tween_property(beam, "modulate:a", 0.45, gather_sec * 1.5)
	for i in _cards.size():
		var lift_off := i * gather_stagger_sec
		gather.tween_method(_pose_gather.bind(i, starts[i], faces_up), 0.0, 1.0, gather_sec).set_delay(lift_off)
		gather.tween_callback(func() -> void: ev_card_gathered.emit(i)).set_delay(lift_off + gather_sec * gather_touch_at)
	var landed := (_cards.size() - 1) * gather_stagger_sec + gather_sec
	gather.tween_callback(func() -> void: ev_opened.emit()).set_delay(maxf(0.0, landed - open_lead_sec))
	await gather.finished
	if not is_inside_tree():
		return
	# 3. Hold: the glow breathes while everybody looks.
	var hold := create_tween().set_speed_scale(speed)
	hold.tween_property(glow, "scale", Vector2.ONE * 1.07, hold_sec * 0.5).set_trans(Tween.TRANS_SINE)
	hold.tween_property(glow, "scale", Vector2.ONE, hold_sec * 0.5).set_trans(Tween.TRANS_SINE)
	await hold.finished
	if not is_inside_tree():
		return
	# 4. Fold into a stack; a spotlight opens over the rank it goes into.
	ev_folded.emit()
	var rank_at := to_local * rank_point
	var fold := create_tween().set_speed_scale(speed).set_parallel(true)
	for i in _cards.size():
		fold.tween_method(_pose_fold.bind(i), 0.0, 1.0, fold_sec).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_IN)
	fold.tween_method(_set_hole_b, Vector3(rank_at.x, rank_at.y, 0.0), Vector3(rank_at.x, rank_at.y, rank_hole_px), rank_light_sec)
	fold.tween_method(_set_light_b, _with_alpha(light_color, 0.0), _with_alpha(light_color, rank_power), rank_light_sec)
	await fold.finished
	if not is_inside_tree():
		return
	# 5. At once: the stack flies into its rank, and a red «−1» pops out of it and flies to the
	# player, whose light turns red.
	var into := to_fan * rank_point
	var stack_at := fan.position
	ev_left.emit()
	minus.size = badge.size
	minus.pivot_offset = badge.size * 0.5
	minus.position = stack_at - badge.size * 0.5
	minus.scale = Vector2.ZERO
	minus.show()
	var leave := create_tween().set_speed_scale(speed).set_parallel(true)
	for i in _cards.size():
		leave.tween_method(_pose_leave.bind(i, into, rank_card_scale), 0.0, 1.0, leave_sec).set_delay((_cards.size() - 1 - i) * leave_stagger_sec)
	leave.tween_property(glow, "modulate:a", 0.0, leave_sec)
	leave.tween_callback(func() -> void: ev_stored.emit()).set_delay(leave_sec + (_cards.size() - 1) * leave_stagger_sec)
	var fly := create_tween().set_speed_scale(speed)
	fly.tween_property(minus, "scale", Vector2.ONE * minus_pop_scale, minus_pop_sec).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	fly.tween_method(_pose_minus.bind(stack_at, badge.get_center()), 0.0, 1.0, minus_fly_sec)
	fly.parallel().tween_method(_set_light_a, _light_a, _with_alpha(penalty_color, seat_penalty_power), minus_fly_sec)
	fly.parallel().tween_property(beam, "modulate", _with_alpha(penalty_color.lightened(0.3), 1.0), minus_fly_sec)
	await fly.finished
	if not is_inside_tree():
		return
	minus.hide()
	ev_penalty.emit()
	ring.show()
	ring.scale = Vector2.ONE * 1.18
	var burn := create_tween().set_speed_scale(speed).set_parallel(true)
	burn.tween_property(ring, "modulate:a", 1.0, 0.08)
	burn.tween_property(ring, "scale", Vector2.ONE, penalty_hold_sec * 0.5).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	burn.tween_property(ring, "modulate:a", 0.0, penalty_hold_sec * 0.6).set_delay(penalty_hold_sec * 0.4)
	await burn.finished
	if leave.is_running():
		await leave.finished
	if not is_inside_tree():
		return
	# 7. The lights go out and the table comes back.
	var clear := create_tween().set_speed_scale(speed).set_parallel(true)
	for node: CanvasItem in [dim, beam]:
		clear.tween_property(node, "modulate:a", 0.0, clear_sec)
	clear.tween_method(_set_light_a, _light_a, _with_alpha(_light_a, 0.0), clear_sec)
	clear.tween_method(_set_hole_b, _hole_b, Vector3(_hole_b.x, _hole_b.y, 0.0), clear_sec)
	clear.tween_method(_set_light_b, _light_b, _with_alpha(light_color, 0.0), clear_sec)
	await clear.finished
	hide()


## Everything dark and closed: nothing of the last four shows when the next starts.
func _reset() -> void:
	modulate.a = 1.0
	dim.modulate.a = 0.0
	_material.set_shader_parameter("rect_size", dim.size)
	_set_hole_a(Vector3.ZERO)
	_set_hole_b(Vector3.ZERO)
	beam.modulate = Color(1, 1, 1, 0)
	_set_light_a(_with_alpha(light_color, 0.0))
	_set_light_b(_with_alpha(light_color, 0.0))
	glow.modulate.a = 0.0
	minus.hide()
	ring.modulate.a = 0.0
	ring.hide()


func _aim_beam(centre: Vector2, reach: float) -> void:
	var foot := reach * beam_spread
	beam.polygon = PackedVector2Array([
		centre + Vector2(-beam_top_half, -beam_length),
		centre + Vector2(beam_top_half, -beam_length),
		centre + Vector2(foot, -reach * 0.6),
		centre + Vector2(-foot, -reach * 0.6),
	])


func _set_hole_a(hole: Vector3) -> void:
	_hole_a = hole
	_material.set_shader_parameter("hole_a", hole)


func _set_hole_b(hole: Vector3) -> void:
	_hole_b = hole
	_material.set_shader_parameter("hole_b", hole)


func _set_light_a(light: Color) -> void:
	_light_a = light
	_material.set_shader_parameter("light_a", light)


func _set_light_b(light: Color) -> void:
	_light_b = light
	_material.set_shader_parameter("light_b", light)


static func _with_alpha(color: Color, alpha: float) -> Color:
	return Color(color.r, color.g, color.b, alpha)


func _slot_of(i: int) -> Vector2:
	var k := float(i) - (_cards.size() - 1) * 0.5
	return Vector2(k * fan_step_px, k * k * fan_drop_px)


func _slot_rotation(i: int) -> float:
	return (float(i) - (_cards.size() - 1) * 0.5) * fan_tilt


func _stack_slot(i: int) -> Vector2:
	return stack_step * float(i)


func _place(node: Control, center: Vector2, rotation_value: float, scale_value: Vector2) -> void:
	node.position = center - card_size * 0.5
	node.rotation = rotation_value
	node.scale = scale_value


func _show_face(node: Control, face_up: bool) -> void:
	node.get_node("Card/Face").visible = face_up
	node.get_node("Card/Back").visible = not face_up


func _pose_gather(t: float, i: int, start: Rect2, faces_up: bool) -> void:
	var node := _cards[i]
	if not node.visible:
		node.visible = true
		ev_card_departed.emit(i)
	node.modulate.a = 1.0
	var travel := smoothstep(0.0, 1.0, t)
	var height := sin(PI * t)
	var center := start.get_center().lerp(_slot_of(i), travel) - Vector2(0, height * gather_lift_px)
	var from_scale := start.size / card_size if start.size.x > 0.0 else Vector2.ONE * 0.2
	var size_scale := from_scale.lerp(Vector2.ONE, travel) * (1.0 + gather_grow * height)
	var width := 1.0
	var face_up := true
	if not faces_up:
		var flip := clampf((t - 0.3) / 0.45, 0.0, 1.0)
		face_up = flip >= 0.5
		width = maxf(0.04, absf(cos(flip * PI)))
	_show_face(node, face_up)
	var side := -1.0 if i % 2 == 0 else 1.0
	_place(node, center, lerpf(0.0, _slot_rotation(i), travel) + side * gather_spin * (1.0 - travel) * height, size_scale * Vector2(width, 1.0))
	var shadow := node.get_node("Shadow") as Control
	shadow.position = Vector2(6, 8 + height * 30)
	shadow.modulate.a = 1.0 - height * 0.5


func _pose_fold(t: float, i: int) -> void:
	var node := _cards[i]
	_place(node, _slot_of(i).lerp(_stack_slot(i), t), lerpf(_slot_rotation(i), 0.0, t), Vector2.ONE * lerpf(1.0, fold_scale, t))


func _pose_leave(t: float, i: int, target: Vector2, target_scale: float) -> void:
	var node := _cards[i]
	var travel := smoothstep(0.0, 1.0, t)
	var height := sin(PI * t)
	var center := _stack_slot(i).lerp(target, travel) - Vector2(0, height * leave_arc_px)
	_place(node, center, 0.0, Vector2.ONE * lerpf(fold_scale, target_scale, travel))
	node.modulate.a = 1.0 - smoothstep(0.8, 1.0, t)
	if t >= 1.0:
		node.visible = false
		node.modulate.a = 1.0


func _pose_minus(t: float, from: Vector2, to: Vector2) -> void:
	var travel := smoothstep(0.0, 1.0, t)
	var center := from.lerp(to, travel) - Vector2(0, sin(PI * t) * minus_arc_px)
	minus.position = center - minus.size * 0.5
	minus.scale = Vector2.ONE * lerpf(minus_pop_scale, 1.0, travel)
