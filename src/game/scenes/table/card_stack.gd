@tool
class_name CardStack
extends Control

## Face-down stack that thickens with its count: an opponent's hand at the seat, the deck, the
## earlier packets lying crosswise under the packet (`lying`).
## Look = the layer nodes in card_stack.tscn (bottom → top); the script only shows and offsets them.

@export var count: int = 0:
	set(value):
		count = maxi(0, value)
		_refresh()
## One card of the stack, in this control's units.
@export var card_size := Vector2(22, 31):
	set(value):
		card_size = value
		_refresh()
## Each upper layer moves this far up (y) and alternates sideways (x).
@export var layer_step := Vector2(0.8, 1.6):
	set(value):
		layer_step = value
		_refresh()
## Alternating tilt of the lower layers (radians): the stack looks squared by hand.
@export var layer_tilt: float = 0.05
## Cards lie crosswise (turned by a quarter); layers still pile up the screen.
@export var lying: bool = false:
	set(value):
		lying = value
		_refresh()
## Back of the deck in play (the table picks one per match); empty keeps the scene's art.
@export var back_texture: Texture2D:
	set(value):
		back_texture = value
		_apply_back()
## Each layer below the top is this much darker, so the edges read as depth.
@export var layer_shade: float = 0.07
## Layers = 1 + floor(sqrt(count - 1) × growth), capped by the layer nodes.
@export var growth: float = 1.5
## Landing punch of the whole stack.
@export var bump_scale: float = 1.14
@export var bump_sec: float = 0.16
## Shuffle before a deal: layers fan out sideways and back.
@export var shuffle_spread: float = 0.55
@export var shuffle_sec: float = 0.8
@export var layers: Control
## Soft shadow under the bottom card.
@export var shadow: Control
@export var shadow_offset := Vector2(1, 2)
## Corner radius of the shadow as a share of the card width: the backs' outline (as the face card's).
@export var shadow_corner_share: float = 0.093

var _bump: Tween


func _ready() -> void:
	resized.connect(_refresh)
	_apply_back()
	_refresh()


## Tilt of a card of this stack on screen.
func card_turn() -> float:
	return get_global_transform().get_rotation() + (PI * 0.5 if lying else 0.0)


## Centre of the top card on screen.
func top_center_global() -> Vector2:
	return get_global_transform() * _layer_center(maxi(0, shown_layers() - 1))


## Visible layers for the current count.
func shown_layers() -> int:
	if count <= 0 or layers == null:
		return 0
	return mini(layers.get_child_count(), 1 + floori(sqrt(float(count - 1)) * growth))


## Middle of the bottom edge of the whole visible pack on screen: the lowest corner of the shown
## layers (their thickness and tilt) under the stack's middle, through its scale and turn. A count
## token sits on it.
func bottom_center_global() -> Vector2:
	var bottom := size.y
	var shown := shown_layers()
	if shown > 0:
		var half := card_size * 0.5
		bottom = -INF
		for i in shown:
			var turn := (layers.get_child(i) as Control).rotation
			bottom = maxf(bottom, _layer_center(i).y + absf(half.x * sin(turn)) + absf(half.y * cos(turn)))
	return get_global_transform() * Vector2(size.x * 0.5, bottom)


## The card on top (departures). An empty stack answers with its base slot.
func top_rect_global() -> Rect2:
	return _layer_rect_global(maxi(0, shown_layers() - 1))


## The bottom card (it never moves with the count): upright on screen.
func base_rect_global() -> Rect2:
	return _layer_rect_global(0)


## Upright bounds of the shown layers on screen (bottom card to top card); the base slot when empty.
func pack_rect_global() -> Rect2:
	return _layer_rect_global(0).merge(top_rect_global())


## Where the next card lands.
func next_rect_global() -> Rect2:
	if layers == null:
		return get_global_rect()
	return _layer_rect_global(mini(shown_layers(), layers.get_child_count() - 1))


func bump() -> void:
	if layers == null or not is_inside_tree():
		return
	if _bump != null and _bump.is_valid():
		_bump.kill()
	layers.pivot_offset = size * 0.5
	layers.scale = Vector2.ONE * bump_scale
	_bump = create_tween()
	_bump.tween_property(layers, "scale", Vector2.ONE, bump_sec).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func shuffle() -> void:
	if layers == null or not is_inside_tree():
		return
	var tween := create_tween()
	tween.tween_method(func(t: float) -> void:
		_refresh()
		var swing := sin(t * TAU * 2.0) * sin(t * PI)
		for i in layers.get_child_count():
			var layer := layers.get_child(i) as Control
			var side := -1.0 if i % 2 == 0 else 1.0
			layer.position.x += side * swing * card_size.x * shuffle_spread * (0.4 + 0.6 * float(i) / maxf(1.0, layers.get_child_count() - 1))
			layer.rotation += side * swing * 0.2
	, 0.0, 1.0, shuffle_sec)
	await tween.finished
	_refresh()


## Upright rect of a layer around its centre on screen (flights turn it by `card_turn`).
func _layer_rect_global(index: int) -> Rect2:
	var transform := get_global_transform()
	var scaled := card_size * transform.get_scale()
	return Rect2(transform * _layer_center(index) - scaled * 0.5, scaled)


## Centre of a layer: the bottom card rests on the bottom edge, upper ones step up and sideways.
func _layer_center(index: int) -> Vector2:
	var footprint := Vector2(card_size.y, card_size.x) if lying else card_size
	var base := Vector2(size.x * 0.5, size.y - footprint.y * 0.5)
	var side := 0.0 if index == 0 else (-1.0 if index % 2 == 0 else 1.0)
	return base + Vector2(side * layer_step.x, -layer_step.y * index)


func _layer_position(index: int) -> Vector2:
	return _layer_center(index) - card_size * 0.5


func _apply_back() -> void:
	if layers == null or back_texture == null:
		return
	for layer in layers.get_children():
		(layer as TextureRect).texture = back_texture
	_refresh()


## Shadow corners follow the card's own corner radius at this stack's size (own copy of the style).
func _shape_shadow() -> void:
	var panel := shadow as Panel
	if panel == null or Engine.is_editor_hint():  # never saved into the scene from the editor
		return
	var style := panel.get_theme_stylebox("panel") as StyleBoxFlat
	if style == null:
		return
	if not panel.has_meta("own_style"):
		style = style.duplicate()
		panel.add_theme_stylebox_override("panel", style)
		panel.set_meta("own_style", true)
	style.set_corner_radius_all(maxi(1, roundi(card_size.x * shadow_corner_share)))


func _refresh() -> void:
	if layers == null:
		return
	var shown := shown_layers()
	var total := layers.get_child_count()
	if shadow != null:
		# The backs fill the card (same outline as the face), so the shadow is the card's own shape.
		_shape_shadow()
		shadow.visible = shown > 0
		shadow.size = card_size
		shadow.pivot_offset = card_size * 0.5
		shadow.rotation = PI * 0.5 if lying else 0.0
		shadow.position = _layer_position(0) + shadow_offset
	for i in total:
		var layer := layers.get_child(i) as Control
		layer.visible = i < shown
		layer.size = card_size
		layer.pivot_offset = card_size * 0.5
		layer.position = _layer_position(i)
		# The top card lies straight; the edges below peek out at small angles.
		var side := -1.0 if i % 2 == 0 else 1.0
		layer.rotation = (PI * 0.5 if lying else 0.0) + (0.0 if i == shown - 1 else side * layer_tilt)
		layer.self_modulate = Color.WHITE.darkened(minf(0.5, layer_shade * maxf(0.0, shown - 1 - i)))
