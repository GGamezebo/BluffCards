@tool
class_name CardStack
extends Control

## Face-down stack that thickens with its count: an opponent's hand at the seat, the deck.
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

var _bump: Tween


func _ready() -> void:
	resized.connect(_refresh)
	_refresh()


## Visible layers for the current count.
func shown_layers() -> int:
	if count <= 0 or layers == null:
		return 0
	return mini(layers.get_child_count(), 1 + floori(sqrt(float(count - 1)) * growth))


## The card on top (departures). An empty stack answers with its base slot.
func top_rect_global() -> Rect2:
	return _layer_rect_global(maxi(0, shown_layers() - 1))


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


func _layer_rect_global(index: int) -> Rect2:
	var origin := _layer_position(index)
	var transform := get_global_transform()
	return Rect2(transform * origin, card_size * transform.get_scale())


func _layer_position(index: int) -> Vector2:
	var base := Vector2((size.x - card_size.x) * 0.5, size.y - card_size.y)
	var side := 0.0 if index == 0 else (-1.0 if index % 2 == 0 else 1.0)
	return base + Vector2(side * layer_step.x, -layer_step.y * index)


func _refresh() -> void:
	if layers == null:
		return
	var shown := shown_layers()
	var total := layers.get_child_count()
	if shadow != null:
		shadow.visible = shown > 0
		shadow.size = card_size
		shadow.position = _layer_position(0) + shadow_offset
	for i in total:
		var layer := layers.get_child(i) as Control
		layer.visible = i < shown
		layer.size = card_size
		layer.pivot_offset = card_size * 0.5
		layer.position = _layer_position(i)
		# The top card lies straight; the edges below peek out at small angles.
		var side := -1.0 if i % 2 == 0 else 1.0
		layer.rotation = 0.0 if i == shown - 1 else side * layer_tilt
		layer.self_modulate = Color.WHITE.darkened(minf(0.5, layer_shade * maxf(0.0, shown - 1 - i)))
