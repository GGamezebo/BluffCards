class_name ReactionAim
extends Control

## Aiming a throw: a pulsing gold ring over every opponent's portrait and the thing to throw hovering
## over the own plate. A tap on a ring picks that player; a tap anywhere else or Esc gives up. The
## game goes on meanwhile; the table moves the rings when the seats move (`retarget`).

signal ev_aimed(seat: int)
signal ev_cancelled

@export var rings_layer: Control
## The thing to throw, hovering over the own plate.
@export var held: TextureRect
@export var ring_scene: PackedScene
@export_group("Feel")
## Rings stand this far outside the portraits.
@export var ring_pad: float = 10.0
## Ring pulse: scale up to this and back, one beat in `pulse_sec`.
@export var pulse_scale: float = 1.08
@export var pulse_sec: float = 0.7
## Size of the held thing and how far it bobs.
@export var held_px: float = 84.0
@export var bob_px: float = 8.0

var _pulses: Array[Tween] = []
var _bob: Tween


func _ready() -> void:
	hide()


func aiming() -> bool:
	return visible


## Starts aiming `picture` from `from` (the own plate, global rect) at `targets` = {seat: portrait rect}.
func start(picture: Texture2D, targets: Dictionary, from: Rect2) -> void:
	held.texture = picture
	held.size = Vector2(held_px, held_px)
	var local := _local(from)
	held.position = Vector2(local.get_center().x - held_px * 0.5, local.position.y - held_px - bob_px)
	show()
	retarget(targets)
	if _bob != null:
		_bob.kill()
	_bob = create_tween().set_loops()
	_bob.tween_property(held, "position:y", held.position.y + bob_px, pulse_sec * 0.5).set_trans(Tween.TRANS_SINE)
	_bob.tween_property(held, "position:y", held.position.y, pulse_sec * 0.5).set_trans(Tween.TRANS_SINE)


## Rings over `targets` again (seats moved, someone left).
func retarget(targets: Dictionary) -> void:
	for pulse in _pulses:
		pulse.kill()
	_pulses.clear()
	for child in rings_layer.get_children():
		rings_layer.remove_child(child)
		child.queue_free()
	if not visible:
		return
	if targets.is_empty():
		cancel()
		return
	for seat in targets:
		var rect := _local(targets[seat]).grow(ring_pad)
		var ring := ring_scene.instantiate() as Button
		rings_layer.add_child(ring)
		ring.position = rect.position
		ring.size = rect.size
		ring.pivot_offset = rect.size * 0.5
		ring.pressed.connect(_aim.bind(int(seat)))
		var pulse := ring.create_tween().set_loops()
		pulse.tween_property(ring, "scale", Vector2.ONE * pulse_scale, pulse_sec * 0.5).set_trans(Tween.TRANS_SINE)
		pulse.tween_property(ring, "scale", Vector2.ONE, pulse_sec * 0.5).set_trans(Tween.TRANS_SINE)
		_pulses.append(pulse)


func cancel() -> void:
	if not visible:
		return
	_stop()
	ev_cancelled.emit()


func _aim(seat: int) -> void:
	_stop()
	ev_aimed.emit(seat)


func _stop() -> void:
	hide()
	retarget({})
	if _bob != null:
		_bob.kill()
		_bob = null


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		accept_event()
		cancel()


func _unhandled_input(event: InputEvent) -> void:
	if visible and event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		cancel()


func _local(rect: Rect2) -> Rect2:
	return get_global_transform().affine_inverse() * rect
