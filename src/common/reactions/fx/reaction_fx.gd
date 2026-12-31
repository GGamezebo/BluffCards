class_name ReactionFx
extends Control

## Reactions shown at the table, the same for every seat: an emotion pops over a face as a medallion,
## a phrase of the local player stands in a bubble over their plate (opponents speak from their seat's
## own bubble). The table passes screen rects (global); the layer draws above the seats and the card
## flights and takes no input.

## An emotion medallion has popped out (sound).
signal ev_emoji_popped
## The local player's bubble has popped out (sound).
signal ev_said
## Throw `id` lifts off from its author.
signal ev_throw_left(id: int)
## Throw `id` hits seat `target` (sound, the target flinches), at the visible contact.
signal ev_throw_hit(id: int, target: int)

@export var config: ReactionFxConfig
@export var emoji_scene: PackedScene
## Bubble of the local player's phrases; hidden until used.
@export var bubble: SpeechBubble
## Picture template of throws, stamps and bits.
@export var sprite_scene: PackedScene

var _say_token: int = 0
var _default_config := ReactionFxConfig.new()


func _ready() -> void:
	bubble.hide()


## An emotion over `face` (a portrait, or the room over the own plate), sized to it. `alive` = its animated medal.
func pop_emoji(face: Rect2, picture: Texture2D, alive: PackedScene = null) -> void:
	if picture == null or not face.has_area():
		return
	var cfg := feel()
	var side := clampf(minf(face.size.x, face.size.y) * cfg.emoji_share, cfg.emoji_min_px, cfg.emoji_max_px)
	var pop := emoji_scene.instantiate() as EmojiPop
	add_child(pop)
	pop.position = _local(face.get_center()) - Vector2(side, side) * 0.5
	pop.play(picture, side, cfg, alive)
	ev_emoji_popped.emit()


## The local player's phrase in a bubble over `over` (their plate), its tail pointing at the plate.
func say(over: Rect2, line: String) -> void:
	if line.is_empty() or not over.has_area():
		return
	var cfg := feel()
	_say_token += 1
	bubble.show_line(line, null, &"NoirSeatReaction")
	var tip := _local(Vector2(over.get_center().x, over.position.y))
	var x := tip.x - bubble.size.x * cfg.say_tail_x
	x = clampf(x, cfg.say_edge, maxf(cfg.say_edge, size.x - cfg.say_edge - bubble.size.x))
	bubble.position = Vector2(x, tip.y - cfg.say_gap - bubble.tail_length - bubble.size.y)
	bubble.set_tail_x(tip.x - x)
	bubble.pop_in()
	ev_said.emit()
	var token := _say_token
	get_tree().create_timer(cfg.say_sec).timeout.connect(func() -> void:
		if token == _say_token and is_instance_valid(bubble):
			bubble.fade_out())


## Throw `id` flies along an arc from `from` to `to` (screen rects) at seat `target` and splats there.
func throw_at(from: Rect2, to: Rect2, look: ThrowLook, id: int, target: int) -> void:
	if look == null or look.icon == null or not from.has_area() or not to.has_area():
		return
	var cfg := feel()
	var start := _local(from.get_center())
	var end := _local(to.get_center())
	if look.gift:
		end.y -= minf(to.size.y, cfg.throw_px) * 0.25
	var missile := _sprite(look.icon, cfg.throw_px * look.flight_scale)
	_fly(0.0, missile, start, end, look, cfg)
	ev_throw_left.emit(id)
	var flight := missile.create_tween()
	flight.tween_method(_fly.bind(missile, start, end, look, cfg), 0.0, 1.0, cfg.throw_sec).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	flight.parallel().tween_callback(func() -> void:
		_impact(end, minf(to.size.x, to.size.y), look, cfg)
		ev_throw_hit.emit(id, target)).set_delay(cfg.throw_sec * (1.0 if look.gift else cfg.throw_touch_at))
	if look.gift:
		flight.tween_property(missile, "position:y", -cfg.throw_px * 0.14, cfg.stamp_hold_sec).as_relative().set_trans(Tween.TRANS_SINE)
		flight.tween_property(missile, "modulate:a", 0.0, cfg.stamp_fade_sec)
	flight.tween_callback(missile.queue_free)


## Drops whatever is showing (the table closes or reopens).
func clear() -> void:
	_say_token += 1
	bubble.hide()
	for child in get_children():
		if child != bubble:
			child.queue_free()


func _fly(t: float, missile: Control, start: Vector2, end: Vector2, look: ThrowLook, cfg: ReactionFxConfig) -> void:
	var lift := 4.0 * t * (1.0 - t)
	missile.position = start.lerp(end, t) + Vector2(0.0, -cfg.throw_arc_px * lift) - missile.size * 0.5
	missile.rotation = TAU * look.spin_turns * t
	missile.scale = Vector2.ONE * (1.0 + (cfg.throw_apex_scale - 1.0) * lift)


func _impact(at: Vector2, target_side: float, look: ThrowLook, cfg: ReactionFxConfig) -> void:
	if look.stamp != null:
		var stamp := _sprite(look.stamp, target_side * look.stamp_scale)
		stamp.position = at - stamp.size * 0.5
		stamp.rotation = deg_to_rad(randf_range(-cfg.stamp_tilt_deg, cfg.stamp_tilt_deg))
		stamp.scale = Vector2.ONE * cfg.stamp_from
		var splat := stamp.create_tween()
		splat.tween_property(stamp, "scale", Vector2.ONE * cfg.stamp_peak, cfg.stamp_pop_sec * cfg.stamp_peak_at).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
		splat.tween_property(stamp, "scale", Vector2.ONE, cfg.stamp_pop_sec * (1.0 - cfg.stamp_peak_at))
		splat.tween_interval(cfg.stamp_hold_sec)
		splat.tween_property(stamp, "modulate:a", 0.0, cfg.stamp_fade_sec)
		splat.tween_callback(stamp.queue_free)
	if look.topping != null:
		_hop(at, target_side, look, cfg)
	if look.particle == null:
		return
	for i in look.particle_count:
		var bit := _sprite(look.particle, cfg.bit_px * randf_range(1.0 - cfg.bit_size_jitter, 1.0 + cfg.bit_size_jitter))
		bit.self_modulate = look.particle_tint
		var angle := TAU * (float(i) + randf_range(-cfg.bit_angle_jitter, cfg.bit_angle_jitter)) / maxf(1.0, look.particle_count)
		var reach := Vector2.from_angle(angle) * look.particle_spread * randf_range(cfg.bit_reach_min, cfg.bit_reach_max)
		var spin := randf_range(-cfg.bit_spin, cfg.bit_spin)
		var burst := bit.create_tween()
		burst.tween_method(func(t: float) -> void:
			var s := t * cfg.bits_sec
			bit.position = at + reach * (1.0 - pow(1.0 - t, 2.0)) + Vector2(0.0, 0.5 * look.particle_gravity * s * s) - bit.size * 0.5
			bit.rotation = spin * t
			bit.modulate.a = 1.0 - t * t, 0.0, 1.0, cfg.bits_sec)
		burst.tween_callback(bit.queue_free)


## One whole piece (the cherry) jumps off the hit, turns and falls out of sight.
func _hop(at: Vector2, target_side: float, look: ThrowLook, cfg: ReactionFxConfig) -> void:
	var piece := _sprite(look.topping, target_side * look.topping_scale)
	var side := 1.0 if randf() < 0.5 else -1.0
	var reach := Vector2(side * target_side * cfg.hop_reach, -target_side * cfg.hop_lift)
	var hop := piece.create_tween()
	hop.tween_method(func(t: float) -> void:
		piece.position = at + Vector2(reach.x * t, reach.y * 4.0 * t * (1.0 - t) + target_side * cfg.hop_fall * t * t) - piece.size * 0.5
		piece.rotation = side * TAU * cfg.hop_turns * t
		piece.modulate.a = 1.0 - smoothstep(0.75, 1.0, t), 0.0, 1.0, cfg.hop_sec)
	hop.tween_callback(piece.queue_free)


func _sprite(texture: Texture2D, side: float) -> Control:
	var sprite := sprite_scene.instantiate() as TextureRect
	add_child(sprite)
	sprite.texture = texture
	sprite.size = Vector2(side, side)
	sprite.pivot_offset = sprite.size * 0.5
	return sprite


## The feel numbers in use (the exported config, or the defaults).
func feel() -> ReactionFxConfig:
	return config if config != null else _default_config


func _local(point: Vector2) -> Vector2:
	return get_global_transform().affine_inverse() * point
