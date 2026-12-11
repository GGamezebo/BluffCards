class_name HandView
extends VBoxContainer

signal ev_selection_changed(selected: Array)
@export var fan: Control
@export var tools: Control
@export var show_toolbar: bool = true
@export var clear_button: Button
@export var card_scene: PackedScene
## Scene units (720-wide phone canvas): match the HTML hand at twice its CSS size.
@export var max_card_size := Vector2(312, 432)
@export var overlap: float = 84.0
## Cards never get shorter than this; deeper stacks crop their lower bodies instead.
## Big pip of a card, as a multiple of the corner suit.
@export var pip_scale: float = 1.9
@export var min_card_height: float = 200.0
## Cards already in hand slide to their new places when cards arrive or leave.
@export var glide_sec: float = 0.32
@export_group("Sound")
## Paper flick when a finger lifts a card into the choice or puts it back (bus, loudness: the node).
@export var card_sound: AudioStreamPlayer
## Flick pitch of a lifted card.
@export var lift_pitch: float = 1.0
## Flick pitch of a card put back: lower, so the two read apart.
@export var drop_pitch: float = 0.84
## Random ± share of the pitch per flick, so a swipe over many cards does not drone.
@export var flick_jitter: float = 0.05
var _hand: Array = []
var _selected: Array[int] = []
var _selectable := false
var _held: CardFace
var _hold_start := Vector2.ZERO
var _painting := false
var _touch_index := -1
var _erase := false
var _visited: Array[int] = []

func _ready() -> void:
	clear_button.pressed.connect(func() -> void:
		_selected.clear()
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
	_held = null
	_painting = false
	_hand = sorted
	for child in fan.get_children():
		fan.remove_child(child)
		child.queue_free()
	for c in _hand:
		var card := card_scene.instantiate() as CardFace
		fan.add_child(card)
		card.card = int(c)
		card.focus_mode = Control.FOCUS_ALL
		card.lift_px = 8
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
		_held = null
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
			old[face.card] = Rect2(face.position, face.size)
	_hand = []
	setup(cards, false, [])
	var by_card := {}
	for child in fan.get_children():
		var face := child as CardFace
		by_card[face.card] = face
		if incoming.has(face.card):
			face.modulate.a = 0.0
		elif old.has(face.card):
			_glide(face, old[face.card])
	var targets: Array = []
	for c in incoming:
		targets.append(by_card.get(int(c)))
	return targets


func _glide(face: CardFace, from: Rect2) -> void:
	var to := Rect2(face.position, face.size)
	if from.is_equal_approx(to):
		return
	face.position = from.position
	face.size = from.size
	var tween := face.create_tween().set_parallel(true).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	tween.tween_property(face, "position", to.position, glide_sec)
	tween.tween_property(face, "size", to.size, glide_sec)


## Hide confirmed played cards without reflowing the hand during the flight.
func take_flight_sources(cards: Array) -> Array:
	var sources: Array = []
	for child in fan.get_children():
		var card := child as CardFace
		if cards.has(card.card):
			# The card stays in the hand until its flight lifts off, so nothing blinks out meanwhile.
			sources.append({"rect": card.get_global_rect(), "card": card.card,
				"depart": func() -> void: card.modulate.a = 0.0})
	return sources


func _layout_cards() -> void:
	var ranks: Array[int] = []
	for value in _hand:
		var rank := Cards.rank_of(int(value))
		if not ranks.has(rank):
			ranks.append(rank)
	if ranks.is_empty() or fan.size.x <= 0:
		return
	var count := ranks.size()
	# Every rank keeps its column and the last card stays whole inside the hand.
	var face_size := Vector2(minf(max_card_size.x, maxf(160.0, fan.size.x / count + overlap)), clampf(492.0 - count * 20.0, 232.0, max_card_size.y))
	face_size.x = minf(face_size.x, fan.size.x)
	var pitch := minf(200.0, (fan.size.x - face_size.x) / maxf(1.0, count - 1.0))
	var left := (fan.size.x - (pitch * (count - 1) + face_size.x)) * 0.5
	var step := clampf(152.0 - count * 4.0, 104.0, 148.0)
	var corner := minf(84.0, pitch)
	var rank_font := clampi(68 - count * 2, 38, 64)
	var suit_size := clampf(58.0 - count * 1.6, 34.0, 52.0)
	var stack_counts := {}
	var deepest := 1
	for value in _hand:
		var rank := Cards.rank_of(int(value))
		stack_counts[rank] = int(stack_counts.get(rank, 0)) + 1
		deepest = maxi(deepest, stack_counts[rank])
	# Bodies may be cropped, but reserve a readable, clickable corner for each card.
	var band := maxf(48.0, (fan.size.y - 20.0) / deepest)
	step = minf(step, band)
	# Card height does not depend on the stack depth: a second row must not shorten the first one,
	# the lower cards of deep stacks are cropped by the hand frame instead.
	face_size.y = minf(face_size.y, maxf(min_card_height, fan.size.y - 20.0))
	rank_font = mini(rank_font, floori(band * 0.52))
	suit_size = minf(suit_size, band * 0.38)
	var in_rank := {}
	for child in fan.get_children():
		var card := child as CardFace
		var rank := Cards.rank_of(card.card)
		var row: int = in_rank.get(rank, 0)
		in_rank[rank] = row + 1
		# Sorted sibling order is the draw AND hit order: higher ranks cover lower ranks.
		card.position = Vector2(left + ranks.find(rank) * pitch, row * step + 16.0)
		card.size = face_size
		card.rank_label.add_theme_font_size_override("font_size", rank_font)
		card.rank_label.position = Vector2(0, 0)
		card.rank_label.size = Vector2(corner, rank_font * 1.25)
		card.rank_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		card.corner_suit.position = Vector2((corner - suit_size) * 0.5, rank_font * 1.12)
		card.corner_suit.size = Vector2(suit_size, suit_size)
		# The big pip sits under the index, inside the strip the next card leaves open.
		var pip := clampf(suit_size * pip_scale, 30.0, minf(face_size.x * 0.42, 96.0))
		var pip_x := minf(face_size.x * 0.5, maxf(corner * 0.5, pitch * 0.56))
		var pip_y := card.corner_suit.position.y + suit_size + pip * 0.75
		card.center_suit.modulate.a = 0.94
		card.center_suit.set_anchors_preset(Control.PRESET_TOP_LEFT)
		card.center_suit.position = Vector2(pip_x - pip * 0.5, minf(pip_y - pip * 0.5, face_size.y - pip - 12.0))
		card.center_suit.size = Vector2(pip, pip)

func _begin_hold(card: CardFace) -> void:
	if not _selectable or card.disabled:
		return
	_held = card
	_painting = true
	_visited.clear()
	_erase = _selected.has(card.card)
	card.grab_focus()
	_paint_card(card)


func _on_fan_input(event: InputEvent) -> void:
	if not _selectable or _held != null:
		return
	var point: Vector2
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
		point = fan.get_global_transform() * event.position
		_touch_index = -1
	elif event is InputEventScreenTouch and event.pressed:
		point = fan.get_global_transform() * event.position
		_touch_index = event.index
	else:
		return
	var card := _card_at(point)
	if card != null:
		_hold_start = point
		_begin_hold(card)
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
		_held = null
		_painting = false
		_touch_index = -1
		get_viewport().set_input_as_handled()
	elif moving:
		# Sample the whole segment so fast swipes cannot skip narrow exposed corners.
		var steps := maxi(1, ceili(point.distance_to(_hold_start) / 8.0))
		for i in range(1, steps + 1):
			_paint_at(_hold_start.lerp(point, float(i) / steps))
		_hold_start = point
		get_viewport().set_input_as_handled()


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT:
		_held = null
		_painting = false
		_touch_index = -1


func _card_at(point: Vector2) -> CardFace:
	if not (fan.get_parent() as Control).get_global_rect().has_point(point):
		return null
	var cards := fan.get_children()
	cards.reverse()
	for child in cards:
		var card := child as CardFace
		if card.visible and card.modulate.a > 0.0 and not card.disabled and card.get_global_rect().has_point(point):
			return card
	return null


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
		_flick(not _erase)
	_changed()


func _flick(lifted: bool) -> void:
	if card_sound == null:
		return
	card_sound.pitch_scale = (lift_pitch if lifted else drop_pitch) * (1.0 + randf_range(-flick_jitter, flick_jitter))
	card_sound.play()

func _on_card_toggled(card: int, on: bool) -> void:
	# Keyboard activation still uses the button's native toggle; pointers use the fan.
	if _selectable:
		_selected.erase(card)
		if on:
			_selected.append(card)
	_changed()

func _changed(emit_change: bool = true) -> void:
	for card in fan.get_children():
		(card as CardFace).set_selected(_selected.has(card.card))
		(card as CardFace).body.get_node("Face").self_modulate = Color("#ffda87") if _selected.has(card.card) else Color.WHITE
	clear_button.disabled = not _selectable or _selected.is_empty()
	clear_button.visible = _selectable and not _selected.is_empty()
	if emit_change:
		ev_selection_changed.emit(_selected.duplicate())
