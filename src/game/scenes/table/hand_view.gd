class_name HandView
extends VBoxContainer

## The player's hand: one column per rank on an arc (`HandFan`), cards of a rank stacked along their
## column. Short hands open as a fan; more ranks and deeper stacks stand straighter and closer, but
## the cards never change size: it belongs to the screen. Press or swipe over cards chooses them.

signal ev_selection_changed(selected: Array)
## A card joined the choice (`lifted`) or went back; `chosen` = cards in the choice after it.
signal ev_card_flicked(lifted: bool, chosen: int)
## The cards left in the hand glide together after others have gone.
signal ev_closed_up
signal ev_fan_fitted(bounds: Rect2, height: float)
@export var fan: Control
@export var tools: Control
@export var show_toolbar: bool = true
@export var clear_button: Button
@export var card_scene: PackedScene
## Shape of the fan: arc, how it straightens, card size (hand_fan.tres).
@export var fan_config: HandFanConfig
## The same without a frame, over the bottom bar: the club room (hand_fan_open.tres).
@export var open_fan_config: HandFanConfig
## The open hand on a PC: a flat arc, every card whole over the bottom bar (hand_fan_pc.tres).
@export var pc_fan_config: HandFanConfig
## Gap between «×» and the edge of the card under it (open hand).
@export var clear_gap: float = 4.0
## Cards already in hand slide to their new places when cards arrive or leave.
@export var glide_sec: float = 0.32
## Finger tremor guard (touch only): a swipe starts only once the finger leaves this radius around
## the press point; until then the gesture is a tap. Pixels of a `swipe_slop_ref_width` screen.
@export var swipe_slop_px: float = 5.0
## Width of the logical viewport `swipe_slop_px` is given for; other widths scale it.
@export var swipe_slop_ref_width: float = 360.0
## The radius never exceeds this share of the strip a dense card leaves open to the finger.
@export_range(0.05, 0.5) var swipe_slop_max_share: float = 0.34
var _hand: Array = []
var _selected: Array[int] = []
var _selectable := false
var _held: CardFace
var _hold_start := Vector2.ZERO
## Where the touch went down, and whether it has left the tremor radius yet.
var _press_point := Vector2.ZERO
var _swiping := true
## Open strip of a card in the current layout (column pitch), in the fan's own units.
var _open_strip: float = 0.0
var _painting := false
var _touch_index := -1
var _erase := false
var _visited: Array[int] = []
var _glide_tween: Tween
var _open_config: HandFanConfig
var _pc := false
var _open_cards := Vector2.ZERO
## The hand's card height and the area and config it was measured for.
var _card_height: float = 0.0
var _measured_for: Array = []
var _available_shadow: StyleBoxFlat
var _plain_shadow: StyleBoxFlat


## Keep a single pair of shared styles even for a full hand.
func set_action_available(available: bool) -> void:
	for face: CardFace in fan.get_children():
		var shadow := face.body.get_node("Shadow") as Panel
		if _plain_shadow == null:
			_plain_shadow = shadow.get_theme_stylebox("panel")
			_available_shadow = _plain_shadow.duplicate()
			_available_shadow.set_border_width_all(2)
			_available_shadow.set_expand_margin_all(1)
			_available_shadow.border_color = Color("bd974fa8")
		var style := _available_shadow if available else _plain_shadow
		if shadow.get_theme_stylebox("panel") != style:
			shadow.add_theme_stylebox_override("panel", style)


## The open hand of the club room: cards of the cloth's `dimensions`; zero = the framed hand.
func set_open_cards(dimensions: Vector2) -> void:
	_open_cards = dimensions
	if dimensions.y <= 0:
		_open_config = null
	elif _open_config != null and is_equal_approx(_open_config.max_height, dimensions.y):
		return
	else:
		_open_config = (pc_fan_config if _pc else open_fan_config).duplicate()
		_open_config.max_height = dimensions.y
		_open_config.aspect = dimensions.x / dimensions.y
	_layout_cards()


## The open hand lies as on a PC (`pc_fan_config`) or as on a phone.
func set_pc(on: bool) -> void:
	if on == _pc:
		return
	_pc = on
	if _open_config != null:
		_open_config = null
		set_open_cards(_open_cards)


func _ready() -> void:
	if fan_config == null:
		fan_config = HandFanConfig.new()
	clear_button.pressed.connect(func() -> void:
		_selected.clear()
		ev_card_flicked.emit(false, 0)
		_changed()
	)
	fan.resized.connect(_layout_cards)
	fan.gui_input.connect(_on_fan_input)

func setup(hand: Array, selectable: bool, selection: Array[int]) -> void:
	var sorted := hand.duplicate()
	sorted.sort()
	_selected.clear()
	for c in selection:
		if sorted.has(c):
			_selected.append(c)
	if sorted == _hand and fan.get_child_count() == _hand.size():
		# Same cards: keep the nodes, so a glide in progress finishes smoothly.
		for card in fan.get_children():
			(card as Control).modulate.a = 1.0
		set_selectable(selectable)
		_changed(false)
		return
	_end_hold()
	_hand = sorted
	for child in fan.get_children():
		fan.remove_child(child)
		child.queue_free()
	for c in _hand:
		var card := card_scene.instantiate() as CardFace
		fan.add_child(card)
		card.card = int(c)
		card.focus_mode = Control.FOCUS_ALL
		card.mouse_filter = Control.MOUSE_FILTER_IGNORE
		card.rank_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
		card.custom_minimum_size = Vector2.ZERO
		card.ev_card_toggled.connect(_on_card_toggled)

	set_selectable(selectable)
	_changed(false)
	_layout_cards()

func selected() -> Array[int]:
	return _selected.duplicate()

func set_selectable(value: bool) -> void:
	_selectable = value
	if not value:
		_end_hold()
	for card in fan.get_children():
		(card as BaseButton).disabled = not value
	# Keep the toolbar slot while watching: cards must not jump at turn boundaries.
	tools.visible = show_toolbar and not _hand.is_empty()
	clear_button.disabled = not value or _selected.is_empty()
	clear_button.visible = value and not _selected.is_empty()

func global_center() -> Vector2:
	return global_position + size * 0.5

## Replay step: show `cards` with the `incoming` ones hidden for flights to land on; cards that
## stay glide from their old places. Returns the landing controls in `incoming` order.
func show_incoming(cards: Array, incoming: Array) -> Array:
	var old := {}
	for child in fan.get_children():
		var face := child as CardFace
		if face.modulate.a > 0.0 and not face.is_queued_for_deletion():
			old[face.card] = _pose_of(face)
	_hand = []
	setup(cards, false, [])
	var by_card := {}
	var closing := false
	for child in fan.get_children():
		var face := child as CardFace
		by_card[face.card] = face
		if incoming.has(face.card):
			face.modulate.a = 0.0
		elif old.has(face.card):
			closing = _glide(face, old[face.card]) or closing
	if closing and incoming.is_empty():
		ev_closed_up.emit()
	var targets: Array = []
	for c in incoming:
		targets.append(by_card.get(int(c)))
	return targets


## False when the card already lies in its place. All cards of one change glide on one timeline.
func _glide(face: CardFace, from: Dictionary) -> bool:
	var to := _pose_of(face)
	if from["center"].is_equal_approx(to["center"]) and from["size"].is_equal_approx(to["size"]) and is_equal_approx(from["angle"], to["angle"]):
		return false
	_place(face, from["center"], from["angle"], from["size"])
	if _glide_tween == null or not _glide_tween.is_valid():
		_glide_tween = create_tween().set_parallel(true).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	_glide_tween.tween_method(func(t: float) -> void:
		_place(face, from["center"].lerp(to["center"], t), lerpf(from["angle"], to["angle"], t), from["size"].lerp(to["size"], t))
	, 0.0, 1.0, glide_sec)
	return true


func _pose_of(face: CardFace) -> Dictionary:
	return {"center": face.position + face.size * 0.5, "angle": face.rotation, "size": face.size}


func _place(face: CardFace, center: Vector2, angle: float, card_size: Vector2) -> void:
	face.size = card_size
	face.pivot_offset = card_size * 0.5
	face.position = center - card_size * 0.5
	face.rotation = angle


## Hide confirmed played cards without reflowing the hand during the flight.
func take_flight_sources(cards: Array) -> Array:
	var sources: Array = []
	for child in fan.get_children():
		var card := child as CardFace
		if cards.has(card.card):
			# The card stays in the hand until its flight lifts off, so nothing blinks out meanwhile.
			sources.append({"rect": TableMotion.card_rect(card.body), "turn": TableMotion.card_turn(card), "card": card.card, "source_face": card,
				"depart": func() -> void: card.modulate.a = 0.0})
	return sources


func _layout_cards() -> void:
	var ranks: Array[int] = []
	var deepest := 1
	var in_rank := {}
	for value in _hand:
		var rank := Cards.rank_of(int(value))
		if not ranks.has(rank):
			ranks.append(rank)
		in_rank[rank] = int(in_rank.get(rank, 0)) + 1
		deepest = maxi(deepest, in_rank[rank])
	if ranks.is_empty() or fan.size.x <= 0:
		return
	if _glide_tween != null:
		_glide_tween.kill()
		_glide_tween = null
	var cfg := fan_config if _open_config == null else _open_config
	if _measured_for != [fan.size, cfg]:
		_measured_for = [fan.size, cfg]
		_card_height = HandFan.card_height(fan.size, cfg)
	var shape := HandFan.fit(ranks.size(), deepest, fan.size, cfg, _card_height)
	_open_strip = shape.pitch if ranks.size() > 1 else shape.card_size.x
	var bounds := Rect2()
	in_rank.clear()
	for child in fan.get_children():
		var card := child as CardFace
		var rank := Cards.rank_of(card.card)
		var row: int = in_rank.get(rank, 0)
		in_rank[rank] = row + 1
		# Sorted sibling order is the draw AND hit order: higher ranks cover lower ranks.
		var column := ranks.find(rank)
		_place(card, shape.center(column, row), shape.angle(column), shape.card_size)
		card.lift_px = shape.lift
		card.set_selected(card.button_pressed)
		_layout_face(card, shape)
		var rect := card.get_global_transform() * Rect2(Vector2.ZERO, card.size)
		bounds = bounds.merge(rect) if bounds.has_area() else rect
	if _open_config != null:
		_place_clear(shape, ranks.size() - 1)
	ev_fan_fitted.emit(bounds, shape.card_size.y)


## «×» of an open hand sits right over the edge of the last rank's back card; chosen, that card
## rises a little under it.
func _place_clear(shape: HandFan, column: int) -> void:
	var turn := shape.angle(column)
	var middle := shape.center(column, 0)
	var to_button := (clear_button.get_parent() as Control).get_global_transform().affine_inverse() * fan.get_global_transform()
	var left := to_button * (middle + (shape.card_size * Vector2(-0.5, -0.5)).rotated(turn))
	var right := to_button * (middle + (shape.card_size * Vector2(0.5, -0.5)).rotated(turn))
	var x := clampf(clear_button.position.x, left.x, right.x)
	var edge := lerpf(left.y, right.y, (x - left.x) / maxf(1.0, right.x - left.x))
	clear_button.position.y = edge - clear_gap - clear_button.size.y


## Index and pip inside the part of the card its neighbours leave open.
func _layout_face(card: CardFace, shape: HandFan) -> void:
	var corner := shape.index_width
	var suit := shape.suit_size
	card.rank_label.add_theme_font_size_override("font_size", shape.rank_font)
	card.rank_label.position = Vector2.ZERO
	card.rank_label.size = Vector2(corner, shape.rank_font * 1.25)
	card.rank_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	card.corner_suit.position = Vector2((corner - suit) * 0.5, shape.rank_font * fan_config.suit_drop)
	card.corner_suit.size = Vector2(suit, suit)
	card.center_suit.modulate.a = 0.94
	card.center_suit.set_anchors_preset(Control.PRESET_TOP_LEFT)
	card.center_suit.size = Vector2(shape.pip_size, shape.pip_size)
	card.center_suit.position = shape.pip_center - card.center_suit.size * 0.5


func _begin_hold(card: CardFace) -> void:
	if not _selectable or card.disabled:
		return
	_held = card
	_painting = true
	_visited.clear()
	_erase = _selected.has(card.card)
	card.grab_focus()
	_paint_card(card)


func _end_hold() -> void:
	_held = null
	_painting = false
	_touch_index = -1
	_swiping = true


## Radius (logical pixels) a touch may wander from its press point and still be a tap.
func _swipe_slop() -> float:
	var scale_x := get_viewport().get_visible_rect().size.x / maxf(1.0, swipe_slop_ref_width)
	var strip := _open_strip * absf(fan.get_global_transform().get_scale().x)
	return minf(swipe_slop_px * scale_x, strip * swipe_slop_max_share)


func _on_fan_input(event: InputEvent) -> void:
	if not _selectable or _held != null:
		return
	var point: Vector2
	var touch := false
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
		point = fan.get_global_transform() * event.position
	elif event is InputEventScreenTouch and event.pressed:
		point = fan.get_global_transform() * event.position
		touch = true
	else:
		return
	var card := _card_at(point)
	if card != null:
		_hold_start = point
		_press_point = point
		_touch_index = event.index if touch else -1
		_swiping = not touch
		_begin_hold(card)
		if _held == null:
			_touch_index = -1
			_swiping = true
		fan.accept_event()


func _input(event: InputEvent) -> void:
	if _held == null or not _selectable:
		return
	var released := false
	var moving := false
	var point := _hold_start
	if _touch_index >= 0:
		if event is InputEventScreenTouch and event.index == _touch_index:
			released = not event.pressed or event.canceled
		elif event is InputEventScreenDrag and event.index == _touch_index:
			point = event.position
			moving = true
	else:
		if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
			released = not event.pressed
		elif event is InputEventMouseMotion:
			point = event.position
			released = (event.button_mask & MOUSE_BUTTON_MASK_LEFT) == 0
			moving = not released
	if released:
		_end_hold()
		get_viewport().set_input_as_handled()
	elif moving:
		if not _swiping:
			# Tremor: a touch still near where it went down is a tap, not a swipe.
			if point.distance_to(_press_point) <= _swipe_slop():
				get_viewport().set_input_as_handled()
				return
			_swiping = true
		# Sample the whole segment so fast swipes cannot skip narrow exposed corners.
		var steps := maxi(1, ceili(point.distance_to(_hold_start) / 8.0))
		for i in range(1, steps + 1):
			_paint_at(_hold_start.lerp(point, float(i) / steps))
		_hold_start = point
		get_viewport().set_input_as_handled()


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT:
		_end_hold()


func _card_at(point: Vector2) -> CardFace:
	if not (fan.get_parent() as Control).get_global_rect().has_point(point):
		return null
	var cards := fan.get_children()
	cards.reverse()
	for child in cards:
		var card := child as CardFace
		if card.visible and card.modulate.a > 0.0 and not card.disabled and (_covers(card, point) or _covers(card.body, point)):
			return card
	return null


## Cards lie tilted: the point is checked in the card's own axes.
func _covers(part: Control, point: Vector2) -> bool:
	return Rect2(Vector2.ZERO, part.size).has_point(part.get_global_transform().affine_inverse() * point)


func _paint_at(point: Vector2) -> void:
	var card := _card_at(point)
	if card != null:
		_paint_card(card)

func _paint_card(card: CardFace) -> void:
	if _visited.has(card.card):
		return
	_visited.append(card.card)
	var was_chosen := _selected.has(card.card)
	_selected.erase(card.card)
	if not _erase:
		_selected.append(card.card)
	if was_chosen == _erase:
		ev_card_flicked.emit(not _erase, _selected.size())
	_changed()


func _on_card_toggled(card: int, on: bool) -> void:
	# Keyboard activation still uses the button's native toggle; pointers use the fan.
	if _selectable:
		_selected.erase(card)
		if on:
			_selected.append(card)
		ev_card_flicked.emit(on, _selected.size())
	_changed()

func _changed(emit_change: bool = true) -> void:
	for card in fan.get_children():
		(card as CardFace).set_selected(_selected.has(card.card))
	clear_button.disabled = not _selectable or _selected.is_empty()
	clear_button.visible = _selectable and not _selected.is_empty()
	if emit_change:
		ev_selection_changed.emit(_selected.duplicate())
