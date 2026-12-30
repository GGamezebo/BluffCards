class_name EmojiPop
extends Control

## One emotion over a face: a round dark medallion with a gold rim holding the emoji. It pops out with
## a spring, flashes a gold ring over a soft glow, sways, then floats up and fades; frees itself.

signal ev_done

## Disc + emoji; scaled and turned around its middle.
@export var medal: Control
@export var icon: TextureRect
@export var ring: Control
## The round disc under a plain emotion; an animated one brings its whole medal.
@export var disc: Control
## Soft gold light behind the medallion (not anchored: sized from the config).
@export var glow: Control


## Plays the whole pop at the current position: `side` px across, tuned by `cfg`.
## `alive` = the scene of an animated emotion (`play()`), it stands in for the disc with the picture.
func play(picture: Texture2D, side: float, cfg: ReactionFxConfig, alive: PackedScene = null) -> void:
	size = Vector2(side, side)
	if alive != null:
		disc.hide()
		icon.hide()
		var figure := alive.instantiate() as Control
		medal.add_child(figure)
		figure.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		figure.call(&"play")
	icon.texture = picture
	var margin := (1.0 - cfg.emoji_inner) * 0.5
	icon.anchor_left = margin
	icon.anchor_top = margin
	icon.anchor_right = 1.0 - margin
	icon.anchor_bottom = 1.0 - margin
	glow.size = size * cfg.glow_scale
	glow.position = (size - glow.size) * 0.5
	for part: Control in [medal, ring, glow]:
		part.pivot_offset = part.size * 0.5
	medal.scale = Vector2.ZERO
	ring.scale = Vector2.ONE * cfg.ring_from
	ring.modulate.a = 0.9
	glow.modulate.a = 0.0

	var pop := create_tween()
	pop.tween_property(medal, "scale", Vector2.ONE * cfg.emoji_peak, cfg.emoji_pop_sec * 0.55).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	pop.tween_property(medal, "scale", Vector2.ONE, cfg.emoji_pop_sec * 0.45).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	var swings := maxi(1, int(round(cfg.emoji_hold_sec / maxf(0.05, cfg.emoji_wobble_sec))))
	var swing_sec := cfg.emoji_hold_sec / swings
	for i in swings:
		var fade := 1.0 - float(i) / swings
		var angle := deg_to_rad(cfg.emoji_wobble_deg) * fade * (1.0 if i % 2 == 0 else -1.0)
		pop.tween_property(medal, "rotation", angle if i < swings - 1 else 0.0, swing_sec).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	pop.tween_property(self, "position:y", position.y - cfg.emoji_rise_px, cfg.emoji_fade_sec).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
	pop.parallel().tween_property(self, "modulate:a", 0.0, cfg.emoji_fade_sec)
	pop.tween_callback(_finish)

	var flash := create_tween().set_parallel()
	flash.tween_property(ring, "scale", Vector2.ONE * cfg.ring_to, cfg.ring_sec).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	flash.tween_property(ring, "modulate:a", 0.0, cfg.ring_sec).set_ease(Tween.EASE_IN)

	var shine := create_tween()
	shine.tween_property(glow, "modulate:a", cfg.glow_alpha, cfg.emoji_pop_sec)
	shine.tween_property(glow, "modulate:a", 0.0, cfg.emoji_hold_sec)


func _finish() -> void:
	ev_done.emit()
	queue_free()
