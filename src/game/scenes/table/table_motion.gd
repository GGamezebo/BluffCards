class_name TableMotion
extends Control

## Flight layer over the table (concept/art-direction «При раздаче и доборе»): a token flies from
## one place to another along an arc — packets to the pile, the pile to its new owner, the deck to
## the players, a four to its rank, the turn marker to the next player. Await `fly`.

@export var token_scene: PackedScene
@export var flying_card_scene: PackedScene = preload("res://src/game/scenes/table/flying_card.tscn")
@export_group("Packet flight")
@export var play_sec: float = 0.76
@export var stagger_sec: float = 0.055
@export var lift_px: float = 100.0
@export var lift_scale: float = 1.18
@export_group("Other flights")
@export var card_sec: float = 0.7
## Give the player time to follow each recipient during the deal and refill.
@export var draw_sec: float = 0.85
@export var turn_sec: float = 0.5
@export var arc_px: float = 34.0
## Colors per token kind.
@export var colors: Dictionary = {
	"play": Color("#f58142"), "collect": Color("#f58142"), "draw": Color("#f58142"),
	"four": Color("#fff3da"), "reveal": Color("#fff3da"), "turn": Color("#ffd675"),
}


## Land on the actual table controls, retaining them until the next server render.
## Only local-hand sources may carry a private card id.
func fly_packet(sources: Array, targets: Array) -> void:
	if targets.is_empty() or sources.is_empty():
		return
	var tween := create_tween().set_parallel(true)
	for i in targets.size():
		var target := targets[i] as Control
		var source: Dictionary = sources[mini(i, sources.size() - 1)]
		var flight := flying_card_scene.instantiate() as Control
		add_child(flight)
		flight.set_meta("packet_flight", true)
		flight.visible = false
		var face := flight.get_node("Card/Face") as CardFace
		var known := source.has("card")
		if known:
			face.card = int(source["card"])
		var start: Rect2 = source["rect"]
		var update := func(t: float) -> void:
			flight.visible = true
			_pose_card(flight, start, target, known, i, t)
		tween.tween_method(update, 0.0, 1.0, play_sec).set_delay(i * stagger_sec)
		tween.tween_callback(func() -> void:
			target.modulate.a = 1.0
			flight.queue_free()
		).set_delay(i * stagger_sec + play_sec)
	await tween.finished


func _pose_card(flight: Control, start: Rect2, target: Control, known: bool, index: int, t: float) -> void:
	var travel := smoothstep(0.0, 0.86, t)
	var height := sin(PI * clampf(t / 0.86, 0.0, 1.0))
	var inverse := get_global_transform().affine_inverse()
	var departure := inverse * start.get_center()
	var arrival := inverse * target.get_global_rect().get_center()
	var center := departure.lerp(arrival, travel) - Vector2(0, height * lift_px)
	var end_size := target.size
	var card_size := start.size.lerp(end_size, travel)
	card_size *= 1.0 + (lift_scale - 1.0) * height
	flight.position = center - end_size * 0.5
	flight.size = end_size
	var card := flight.get_node("Card") as Control
	var face := card.get_node("Face") as CardFace
	var back := card.get_node("Back") as Control
	var shadow := flight.get_node("Shadow") as Control
	card.size = end_size
	card.pivot_offset = end_size * 0.5
	var flip := clampf(t / 0.52, 0.0, 1.0)
	face.visible = known and flip < 0.5
	back.visible = not face.visible
	var turn_width := maxf(0.035, absf(cos(flip * PI))) if known else 1.0
	card.scale = card_size / end_size * Vector2(turn_width, 1.0 - height * 0.09)
	var direction := -1.0 if index % 2 == 0 else 1.0
	card.rotation = direction * (0.12 * (1.0 - travel) + 0.08 * height)
	# Shadow separates from the airborne card and tightens at contact.
	shadow.size = end_size
	shadow.pivot_offset = end_size * 0.5
	shadow.position = Vector2(4, 5 + height * 34)
	shadow.scale = card_size / end_size * (1.0 + height * 0.08)
	shadow.rotation = card.rotation
	shadow.modulate.a = (1.0 - height * 0.5) * (1.0 - smoothstep(0.86, 1.0, t))
	var contact := smoothstep(0.86, 1.0, t)
	card.modulate.a = 1.0 - contact
	target.modulate.a = contact


func fly(from: Vector2, to: Vector2, text: String, kind: String) -> void:
	var token := token_scene.instantiate() as Control
	add_child(token)
	var label := token.get_node("Label") as Label
	label.text = text
	token.self_modulate = colors.get(kind, Color.WHITE)
	if kind in ["play", "collect", "draw"]:
		token.custom_minimum_size = Vector2(80, 114)
		var art := TextureRect.new()
		art.texture = preload("res://assets/art/cards/card_back.svg")
		art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		art.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		art.mouse_filter = Control.MOUSE_FILTER_IGNORE
		token.add_child(art)
		token.move_child(art, 0)
		token.self_modulate = Color.WHITE
		label.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
		label.add_theme_color_override("font_color", Color.WHITE)
		label.add_theme_color_override("font_shadow_color", Color("#38291e"))
		label.add_theme_constant_override("shadow_offset_y", 2)
	token.reset_size()
	var half := token.size * 0.5
	var start := from - global_position - half
	var finish := to - global_position - half
	token.position = start
	token.rotation = -0.2
	var seconds := turn_sec if kind == "turn" else card_sec
	if kind == "draw":
		seconds = draw_sec
	var tween := create_tween()
	tween.tween_method(func(t: float) -> void:
		var p := start.lerp(finish, t)
		p.y -= sin(t * PI) * arc_px
		token.position = p
		token.rotation = lerpf(-0.2, 0.0, t)
	, 0.0, 1.0, seconds).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	await tween.finished
	token.queue_free()


func shake(node: Control, strength: float = 10.0) -> void:
	var origin := node.position
	var tween := create_tween()
	for i in 6:
		tween.tween_property(node, "position", origin + Vector2(randf_range(-strength, strength), randf_range(-strength * 0.4, strength * 0.4)), 0.04)
	tween.tween_property(node, "position", origin, 0.05)
