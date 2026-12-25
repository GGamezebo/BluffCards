class_name ComicPlate
extends CanvasLayer

## A big plate in the style of a classic comic: a slanted ink panel with Masha, her speech balloon
## with a picture made of cards, and the player's answers as speech clouds. It covers the table and takes all input while it is open. The look is
## in the scene; the script fills it from a `ComicPlateContent` and plays the entrance: the panel slams in,
## the balloon, its cards and the star pop, then the answers come. A plate with `hold_sec` has no buttons: it is a
## quick splash that goes by itself.

## The panel hits the page.
signal ev_shown
## Gone again with this answer (`Choice`); a tap counts as the main one.
signal ev_closed(choice: int)

enum Choice { MAIN, SECOND, THIRD }

@export_group("Nodes")
@export var root: Control
@export var shade: ColorRect
@export var lines: ColorRect
@export var panel: Control
@export var picture: Polygon2D
@export var burst: Control
@export var burst_label: Label
@export var balloon: Control
@export var tail: Node2D
@export var title_label: Label
@export var text_label: Label
## The picture in the balloon: cards and a sum after them («= −1»).
@export var picture_row: Control
@export var cards_box: Control
@export var sum_label: Label
@export var card_scene: PackedScene
@export var actions: Control
@export var action_button: Button
@export var second_button: Button
@export var third_button: Button
@export_group("Motion")
## The panel starts this much bigger…
@export var slam_scale: float = 1.35
## …and turned by this much, and lands within this time.
@export var slam_turn_deg: float = -7.0
@export var slam_sec: float = 0.26
## Rest tilt of the panel.
@export var tilt_deg: float = -1.6
## Pause between the panel, the balloon, the star and the buttons.
@export var beat_sec: float = 0.16
## The balloon and the star pop out within this time, the balloon from this share of its size.
@export var pop_sec: float = 0.3
@export var pop_from: float = 0.4
## The cards of the picture pop one after another.
@export var card_step_sec: float = 0.1
## The buttons fade in.
@export var actions_sec: float = 0.2
## The plate fades out, the panel swelling to this size.
@export var close_sec: float = 0.18
@export var close_scale: float = 1.06
## The tail keeps this far from the balloon's corners.
@export var tail_inset: float = 60.0

var _plate: ComicPlateContent
var _ready_to_close: bool = false
var _tween: Tween


func _ready() -> void:
	action_button.pressed.connect(_close.bind(Choice.MAIN))
	second_button.pressed.connect(_close.bind(Choice.SECOND))
	third_button.pressed.connect(_close.bind(Choice.THIRD))
	root.gui_input.connect(_on_root_input)
	root.resized.connect(_fit_lines)
	balloon.resized.connect(_place_tail)
	_fit_lines()
	hide()


## Android's «back» must not open the table's menu under the plate.
func _input(event: InputEvent) -> void:
	if visible and event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()


func is_open() -> bool:
	return visible


## `extras` = what this moment adds to the plate: `burst` words in the star (a score), `text` instead of
## the plate's own under the title, `cards` a picture ({"card"} = a face, {"claim"} = a closed card with
## its claimed rank), `picture` a ready Control instead of cards (the plate keeps and frees it), `sum`
## words after them.
func open(content: ComicPlateContent, extras: Dictionary = {}) -> void:
	_plate = content
	var shout := str(extras.get("burst", ""))
	var text := str(extras.get("text", ""))
	_fill(shout if not shout.is_empty() else content.burst, text if not text.is_empty() else content.text)
	_draw_picture(extras.get("cards", []), extras.get("picture"), str(extras.get("sum", "")))
	_ready_to_close = false
	for part: CanvasItem in [shade, lines, panel, balloon, burst, actions]:
		part.modulate.a = 0.0
	show()
	_enter()


func _fill(shout: String, text: String) -> void:
	title_label.text = _plate.title
	text_label.text = text
	text_label.visible = not text.is_empty()
	actions.visible = not _brief()
	action_button.text = _plate.action
	second_button.text = _plate.second_action
	second_button.visible = not _plate.second_action.is_empty()
	third_button.text = _plate.third_action
	third_button.visible = not _plate.third_action.is_empty()
	burst.visible = not shout.is_empty()
	burst_label.text = shout
	if _plate.art != null:
		picture.texture = _plate.art
		picture.uv = _art_uv()


func _draw_picture(cards: Array, drawn: Control, sum: String) -> void:
	for old in cards_box.get_children():
		cards_box.remove_child(old)
		old.queue_free()
	picture_row.visible = drawn != null or not cards.is_empty()
	sum_label.text = sum
	sum_label.visible = not sum.is_empty()
	if drawn != null:
		cards_box.add_child(drawn)
	for card: Dictionary in cards:
		var node := card_scene.instantiate() as PlateCard
		cards_box.add_child(node)
		node.setup(card)


## The picture's part under each corner of the slanted panel.
func _art_uv() -> PackedVector2Array:
	var region := _plate.art_region
	var uv := PackedVector2Array()
	for point in picture.polygon:
		var share := point / panel.size
		if _plate.mirrored:
			share.x = 1.0 - share.x
		uv.append(region.position + region.size * share)
	return uv


func _enter() -> void:
	_stop()
	_place_tail()
	panel.pivot_offset = panel.size * 0.5
	panel.scale = Vector2.ONE * slam_scale
	panel.rotation_degrees = slam_turn_deg
	balloon.scale = Vector2.ONE * pop_from
	burst.pivot_offset = burst.size * 0.5
	burst.scale = Vector2.ZERO
	_tween = create_tween().set_parallel()
	_tween.tween_property(shade, "modulate:a", 1.0, slam_sec)
	_tween.tween_property(lines, "modulate:a", 1.0, slam_sec * 2.0)
	_tween.tween_property(panel, "modulate:a", 1.0, slam_sec * 0.5)
	_tween.tween_property(panel, "scale", Vector2.ONE, slam_sec).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_tween.tween_property(panel, "rotation_degrees", tilt_deg, slam_sec).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_tween.tween_callback(ev_shown.emit).set_delay(slam_sec * 0.6)
	_pop(balloon, slam_sec + beat_sec)
	_pop(burst, slam_sec + beat_sec * 2.5)
	var last := slam_sec + beat_sec * 3.0
	for card: Control in cards_box.get_children():
		card.offset_transform_scale = Vector2.ZERO
		_tween.tween_property(card, "offset_transform_scale", Vector2.ONE, pop_sec).set_delay(last).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		last += card_step_sec
	sum_label.modulate.a = 0.0
	_tween.tween_property(sum_label, "modulate:a", 1.0, pop_sec).set_delay(last)
	_tween.tween_property(actions, "modulate:a", 1.0, actions_sec).set_delay(last)
	_tween.tween_callback(func() -> void: _ready_to_close = true).set_delay(last)
	if _brief():
		_tween.tween_callback(_close.bind(Choice.MAIN)).set_delay(last + _plate.hold_sec)


func _brief() -> bool:
	return _plate.hold_sec > 0.0


func _pop(part: Control, delay: float) -> void:
	_tween.tween_property(part, "modulate:a", 1.0, pop_sec * 0.3).set_delay(delay)
	_tween.tween_property(part, "scale", Vector2.ONE, pop_sec).set_delay(delay).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func _close(choice: int) -> void:
	if not _ready_to_close:
		return
	_ready_to_close = false
	_stop()
	_tween = create_tween().set_parallel()
	for part: CanvasItem in [shade, lines, panel, balloon, burst, actions]:
		_tween.tween_property(part, "modulate:a", 0.0, close_sec)
	_tween.tween_property(panel, "scale", Vector2.ONE * close_scale, close_sec)
	_tween.chain().tween_callback(func() -> void:
		hide()
		ev_closed.emit(choice))


func _on_root_input(event: InputEvent) -> void:
	var tap := event as InputEventMouseButton
	if tap != null and tap.pressed and tap.button_index == MOUSE_BUTTON_LEFT and (_brief() or not second_button.visible):
		_close(Choice.MAIN)


## The balloon pops out of its tail; its size settles a moment after the texts change.
func _place_tail() -> void:
	var at := _plate.tail_x if _plate != null else 0.5
	tail.position = Vector2(clampf(balloon.size.x * at, tail_inset, maxf(tail_inset, balloon.size.x - tail_inset)), 0.0)
	balloon.pivot_offset = tail.position


func _fit_lines() -> void:
	(lines.material as ShaderMaterial).set_shader_parameter("rect_size", root.size)


func _stop() -> void:
	if _tween != null and _tween.is_valid():
		_tween.kill()
	_tween = null
