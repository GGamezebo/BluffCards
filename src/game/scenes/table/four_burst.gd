class_name FourBurst
extends Control

## «Четвёрка» for everybody at the table (concept/reactions «веер четвёрки»): the four cards fly in
## from the player and open in a fan over a dimmed screen with the news, then fold into a stack and
## leave the game towards their rank on the strip. Await `play`; texts and places come from the table.

## Card `index` of the four arrives in the fan.
signal ev_card_gathered(index: int)
## The title pops up over the open fan.
signal ev_news_popped
## The fan starts to fold into a stack.
signal ev_folded
## The stack lifts off towards its rank.
signal ev_left

@export var dim: Control
@export var glow: Control
@export var title_label: Label
@export var who_label: Label
@export var badge: Control
@export var badge_label: Label
## Origin of the fan; holds the four card nodes (flying_card.tscn: Shadow, Card/Face, Card/Back).
@export var fan: Control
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
## Size of a card arriving at the rank strip, relative to `card_size`.
@export var leave_scale: float = 0.26
## Arc height on the way to the rank strip.
@export var leave_arc_px: float = 80.0
## Extra size of a card at the top of its flight in.
@export var gather_grow: float = 0.12
@export_group("Timing")
## Screen dims before the cards fly in.
@export var dim_sec: float = 0.25
## Flight of one card into the fan.
@export var gather_sec: float = 0.62
@export var gather_stagger_sec: float = 0.09
## A card has arrived for the ear (`ev_card_gathered`) at this share of its eased flight.
@export_range(0.5, 1.0) var gather_touch_at: float = 0.82
@export var gather_lift_px: float = 70.0
## Spin of a card on its way in (radians at the top of the arc).
@export var gather_spin: float = 0.7
## Title, name and badge pop in this long.
@export var pop_sec: float = 0.42
## Everybody reads the news.
@export var hold_sec: float = 1.15
@export var fold_sec: float = 0.36
## Flight of the stack to the rank strip.
@export var leave_sec: float = 0.55
@export var leave_stagger_sec: float = 0.05

var _cards: Array[Control] = []
## Back of the deck in play (set by the table): the four show it while they turn over.
var back_texture: Texture2D:
	set(value):
		back_texture = value
		for node in fan.get_children():
			(node.get_node("Card/Back") as CardBack).back_texture = value


func _ready() -> void:
	for child in fan.get_children():
		_cards.append(child as Control)
	hide()


## `sources` = global rects the cards start from (their places in the player's hand or stack);
## `faces_up` when they already show their faces there. `destination` = global point they leave to.
func play(title: String, who: String, note: String, cards: Array, sources: Array, faces_up: bool, destination: Vector2) -> void:
	title_label.text = title
	who_label.text = who
	badge_label.text = note
	show()
	modulate.a = 1.0
	dim.modulate.a = 0.0
	glow.modulate.a = 0.0
	for label in [title_label, who_label, badge]:
		(label as Control).modulate.a = 0.0
	var to_fan := fan.get_global_transform().affine_inverse()
	var starts: Array[Rect2] = []
	for i in _cards.size():
		var node := _cards[i]
		(node.get_node("Card/Face") as CardFace).card = int(cards[mini(i, cards.size() - 1)]) if not cards.is_empty() else 0
		var source: Rect2 = sources[mini(i, sources.size() - 1)] if not sources.is_empty() else Rect2(fan.global_position, Vector2.ZERO)
		starts.append(Rect2(to_fan * source.position, source.size * to_fan.get_scale()))
		node.size = card_size
		node.pivot_offset = card_size * 0.5
		(node.get_node("Card") as Control).size = card_size
		(node.get_node("Shadow") as Control).size = card_size
		node.visible = false
	# 1. Gather: the cards fly in and open into a fan; the news pops up.
	var gather := create_tween().set_parallel(true)
	gather.tween_property(dim, "modulate:a", 1.0, dim_sec)
	glow.pivot_offset = glow.size * 0.5
	glow.scale = Vector2.ONE * 0.6
	gather.tween_property(glow, "modulate:a", 1.0, gather_sec).set_delay(dim_sec)
	gather.tween_property(glow, "scale", Vector2.ONE, gather_sec).set_delay(dim_sec).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	for i in _cards.size():
		var lift_off := dim_sec * 0.5 + i * gather_stagger_sec
		gather.tween_method(_pose_gather.bind(i, starts[i], faces_up), 0.0, 1.0, gather_sec).set_delay(lift_off)
		gather.tween_callback(func() -> void: ev_card_gathered.emit(i)).set_delay(lift_off + gather_sec * gather_touch_at)
	var landed := dim_sec * 0.5 + (_cards.size() - 1) * gather_stagger_sec + gather_sec
	_pop(gather, title_label, landed - 0.2)
	gather.tween_callback(func() -> void: ev_news_popped.emit()).set_delay(maxf(0.0, landed - 0.2))
	_pop(gather, who_label, landed - 0.05)
	_pop(gather, badge, landed + 0.1)
	await gather.finished
	if not is_inside_tree():
		return
	# 2. Hold: the glow breathes while everybody reads.
	var hold := create_tween()
	hold.tween_property(glow, "scale", Vector2.ONE * 1.07, hold_sec * 0.5).set_trans(Tween.TRANS_SINE)
	hold.tween_property(glow, "scale", Vector2.ONE, hold_sec * 0.5).set_trans(Tween.TRANS_SINE)
	await hold.finished
	if not is_inside_tree():
		return
	# 3. Fold into a stack.
	ev_folded.emit()
	var fold := create_tween().set_parallel(true)
	for i in _cards.size():
		fold.tween_method(_pose_fold.bind(i), 0.0, 1.0, fold_sec).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_IN)
	await fold.finished
	if not is_inside_tree():
		return
	# 4. The stack leaves the game towards its rank; the screen clears behind it.
	var target := to_fan * destination
	ev_left.emit()
	var leave := create_tween().set_parallel(true)
	for i in _cards.size():
		leave.tween_method(_pose_leave.bind(i, target), 0.0, 1.0, leave_sec).set_delay((_cards.size() - 1 - i) * leave_stagger_sec)
	for node in [dim, glow, title_label, who_label, badge]:
		leave.tween_property(node, "modulate:a", 0.0, leave_sec * 0.8)
	await leave.finished
	hide()


func _pop(tween: Tween, node: Control, delay: float) -> void:
	node.pivot_offset = node.size * 0.5
	node.scale = Vector2.ONE * 0.4
	tween.tween_property(node, "modulate:a", 1.0, pop_sec * 0.45).set_delay(maxf(0.0, delay))
	tween.tween_property(node, "scale", Vector2.ONE, pop_sec).set_delay(maxf(0.0, delay)).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func _slot(i: int) -> Vector2:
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
	node.visible = true
	var travel := smoothstep(0.0, 1.0, t)
	var height := sin(PI * t)
	var center := start.get_center().lerp(_slot(i), travel) - Vector2(0, height * gather_lift_px)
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
	_place(node, _slot(i).lerp(_stack_slot(i), t), lerpf(_slot_rotation(i), 0.0, t), Vector2.ONE * lerpf(1.0, fold_scale, t))


func _pose_leave(t: float, i: int, target: Vector2) -> void:
	var node := _cards[i]
	var travel := smoothstep(0.0, 1.0, t)
	var height := sin(PI * t)
	var center := _stack_slot(i).lerp(target, travel) - Vector2(0, height * leave_arc_px)
	var side := 1.0 if i % 2 == 0 else -1.0
	_place(node, center, travel * 0.25 * side, Vector2.ONE * lerpf(fold_scale, leave_scale, travel))
	node.modulate.a = 1.0 - smoothstep(0.75, 1.0, t)
	if t >= 1.0:
		node.visible = false
		node.modulate.a = 1.0
