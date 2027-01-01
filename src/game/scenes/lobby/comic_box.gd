class_name ComicBox
extends PanelContainer

## Masha's caption in a rounded comic-like box (the welcome only). The look is nodes and theme
## variations of the owner's scene; this script only pops the box in along a short arc. It moves by the
## offset transform: the box keeps its place in the layout and a container never resets the motion.

@export_group("Pop")
## Seconds of the swing and the growth.
@export var pop_sec: float = 0.42
## Seconds of the fade-in.
@export var fade_sec: float = 0.21
## Start angle (degrees) of the swing around `pop_pivot`.
@export var pop_swing_deg: float = 7.0
## Pivot of the swing in sizes of the box (far below-left = a short, gentle arc).
@export var pop_pivot: Vector2 = Vector2(-0.25, 4.0)
## Scale the box starts from.
@export var pop_from_scale: float = 0.78
## Seconds of the fade-out when its words are over.
@export var leave_sec: float = 0.26

var _tween: Tween


func _ready() -> void:
	offset_transform_enabled = true
	offset_transform_pivot_ratio = pop_pivot


## Invisible at once (its slot in the layout stays), pops in after `delay` seconds.
func pop(delay: float = 0.0) -> void:
	drop()
	_tween = create_tween().set_parallel()
	_tween.tween_property(self, "offset_transform_rotation", 0.0, pop_sec).from(deg_to_rad(pop_swing_deg)) \
		.set_delay(delay).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	_tween.tween_property(self, "offset_transform_scale", Vector2.ONE, pop_sec).from(Vector2.ONE * pop_from_scale) \
		.set_delay(delay).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_tween.tween_property(self, "modulate:a", 1.0, fade_sec).from(0.0).set_delay(delay)


## Melts away from where it is; one still waiting for its delay never comes.
func leave() -> void:
	if _tween != null:
		_tween.kill()
	_tween = create_tween()
	_tween.tween_property(self, "modulate:a", 0.0, leave_sec * modulate.a)


## The pop is ahead: its delay has not passed yet.
func is_waiting() -> bool:
	return _tween != null and _tween.is_valid() and modulate.a == 0.0


## Cancels a waiting or running pop and hides the box; its slot in the layout stays.
func drop() -> void:
	if _tween != null:
		_tween.kill()
		_tween = null
	modulate.a = 0.0
