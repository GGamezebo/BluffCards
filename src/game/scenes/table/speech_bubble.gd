class_name SpeechBubble
extends PanelContainer

## A noir speech bubble: dark panel with a gold rim, cream text, an optional picture and a tail
## hanging from its bottom edge towards the speaker. The owner places the bubble and its tail
## (`set_tail_x`); the bubble only shows its line, pops in from the tail and fades out.

@export var label: Label
@export var icon: TextureRect
## Tail pointing down at the speaker, drawn at the bubble's bottom edge.
@export var tail: Node2D
## How far the tail tip hangs below the bubble's bottom edge.
@export var tail_length: float = 17.0
@export_group("Pop")
## Pop-in grows from the tail tip from this scale…
@export var pop_from: float = 0.7
## …past this one…
@export var pop_peak: float = 1.05
## …and settles within this time.
@export var pop_sec: float = 0.22
@export var fade_sec: float = 0.2
## The tail keeps this far from the bubble's corners.
@export var tail_inset: float = 20.0

var _tween: Tween


## Shows `line` and/or `picture` in the label look `variation`; both empty hides the bubble.
## Returns whether the bubble shows. Stops a running pop or fade.
func show_line(line: String, picture: Texture2D, variation: StringName = &"NoirBubbleLabel") -> bool:
	_stop()
	label.theme_type_variation = variation
	label.text = line
	label.visible = not line.is_empty()
	icon.texture = picture
	icon.visible = picture != null
	visible = label.visible or icon.visible
	if visible:
		reset_size()
	return visible


## Tail at `x` along the bubble's bottom edge (kept off the corners).
func set_tail_x(x: float) -> void:
	tail.position = Vector2(clampf(x, tail_inset, maxf(tail_inset, size.x - tail_inset)), size.y)


## Grows out of the tail tip with a small overshoot.
func pop_in() -> void:
	_stop()
	pivot_offset = tail.position
	scale = Vector2.ONE * pop_from
	modulate.a = 0.0
	_tween = create_tween()
	_tween.tween_property(self, "scale", Vector2.ONE * pop_peak, pop_sec * 0.6).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	_tween.parallel().tween_property(self, "modulate:a", 1.0, pop_sec * 0.5)
	_tween.tween_property(self, "scale", Vector2.ONE, pop_sec * 0.4).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)


## Fades away, then hides.
func fade_out() -> void:
	if not visible:
		return
	_stop()
	_tween = create_tween()
	_tween.tween_property(self, "modulate:a", 0.0, fade_sec)
	_tween.tween_callback(hide)


func _stop() -> void:
	if _tween != null and _tween.is_valid():
		_tween.kill()
	_tween = null
	scale = Vector2.ONE
	modulate.a = 1.0
