class_name HintCloud
extends PanelContainer

## A speech cloud over the cloth: one short phrase that pops out of its tail. The look is in the scene;
## the owner puts it in place and says which side the tail hangs on.

## Where the tail points.
enum Tail { UP, DOWN, LEFT }

@export_group("Nodes")
@export var label: Label
@export var tail: Node2D
## How far the tail's tip stands out of the cloud.
@export var tail_length: float = 16.0
## …and how close to a corner it may slide, as a share of the side.
@export_range(0.0, 0.5) var tail_margin: float = 0.16
## A cloud beside its thing never shrinks below this.
@export_range(0.3, 1.0) var least_fit: float = 0.7
## No room over the hand: the cloud stands at this share of the hand's width, where the outer cards of
## the fan lie lower than its top by this share of its height.
@export_range(0.0, 1.0) var hand_aside: float = 0.86
@export_range(0.0, 1.0) var hand_aside_drop: float = 0.12
@export_group("Pop")
## The cloud pops out of its tail within this time, from this share of its size.
@export var pop_sec: float = 0.3
@export var pop_from: float = 0.6
@export var fade_sec: float = 0.14

## The cloud rests at this scale (a long phrase where there is little room).
var fit: float = 1.0:
	set(value):
		fit = value
		_show_pop(_popped)
var _side := Tail.UP
var _share := 0.5
var _popped: float = 1.0
var _tween: Tween


func _ready() -> void:
	modulate.a = 0.0
	resized.connect(_hang_tail)
	_hang_tail()


func say(text: String) -> void:
	label.text = text
	reset_size()
	_hang_tail()
	modulate.a = 0.0
	_stop()
	_tween = create_tween().set_parallel()
	_tween.tween_property(self, "modulate:a", 1.0, pop_sec * 0.4)
	_tween.tween_method(_show_pop, pop_from, 1.0, pop_sec).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func fade() -> void:
	_stop()
	_tween = create_tween()
	_tween.tween_property(self, "modulate:a", 0.0, fade_sec)


## Puts the tip of the tail at `tip` (parent space); the cloud keeps between `left` and `right`: over its
## thing it moves aside along the tail, beside it it shrinks.
func point_at(tip: Vector2, side: Tail, left: float, right: float) -> void:
	_side = side
	_share = 0.5
	fit = clampf((right - tip.x - tail_length) / maxf(1.0, size.x), least_fit, 1.0) if side == Tail.LEFT else 1.0
	position = tip - _way() * tail_length * fit - _root()
	if side != Tail.LEFT:
		position.x = clampf(position.x, left, maxf(left, right - size.x))
		_share = clampf((tip.x - position.x) / maxf(1.0, size.x), tail_margin, 1.0 - tail_margin)
	_hang_tail()


## Places beside a thing (`spot`, parent space), the tip of the tail `gap` away from it.
func stand_over(spot: Rect2, gap: float, left: float, right: float) -> void:
	point_at(Vector2(spot.get_center().x, spot.position.y - gap), Tail.DOWN, left, right)


func stand_under(spot: Rect2, gap: float, left: float, right: float) -> void:
	point_at(Vector2(spot.get_center().x, spot.end.y + gap), Tail.UP, left, right)


## On its right, at this share of its height.
func stand_beside(spot: Rect2, height: float, gap: float, left: float, right: float) -> void:
	point_at(Vector2(spot.end.x + gap, lerpf(spot.position.y, spot.end.y, height)), Tail.LEFT, left, right)


## Over the hand; what lies above it ends at `floor_y`.
func stand_over_hand(spot: Rect2, floor_y: float, gap: float, left: float, right: float) -> void:
	var tip := Vector2(spot.get_center().x, spot.position.y - gap)
	if tip.y - tail_length - size.y < floor_y:
		tip = Vector2(lerpf(spot.position.x, spot.end.x, hand_aside), tip.y + spot.size.y * hand_aside_drop)
	point_at(tip, Tail.DOWN, left, right)


func _show_pop(share: float) -> void:
	_popped = share
	scale = Vector2.ONE * fit * share


func _hang_tail() -> void:
	tail.position = _root()
	tail.rotation = _way().angle() + PI * 0.5
	pivot_offset = tail.position


## Where the tail leaves the cloud.
func _root() -> Vector2:
	match _side:
		Tail.DOWN:
			return Vector2(size.x * _share, size.y)
		Tail.LEFT:
			return Vector2(0.0, size.y * _share)
	return Vector2(size.x * _share, 0.0)


func _way() -> Vector2:
	match _side:
		Tail.DOWN:
			return Vector2.DOWN
		Tail.LEFT:
			return Vector2.LEFT
	return Vector2.UP


func _stop() -> void:
	if _tween != null and _tween.is_valid():
		_tween.kill()
