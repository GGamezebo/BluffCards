class_name MomentBlock
extends PanelContainer

## «Момент партии» under the result: the packet's author with their claim («К × 3»), the whole
## packet as a fan with the one checked card lit gold under a magnifier, the taken pile with its
## count and an arrow to the checker who took it. Look lives in moment_block.tscn (+ moment_card.tscn).
## The script fills it from the plain `result.moment` of the server view and lays out the fan: each
## card slot of the row turns its own parts (glow, back, face, lens) around the card's bottom centre,
## so the row container never resets the tilt. Later cards lie over earlier ones, leaving every rank
## corner open. The checked card is face up at once; the others lie face down until the block first
## comes into view inside its scroll, then turn over once, back to face.

@export var card_scene: PackedScene
@export_group("Nodes")
@export var claim_label: Label
@export var author_face: Avatar
@export var author_name: Label
@export var fan_scroll: ScrollContainer
## Holds the row inside the fan's window; its side margins keep the glow and the tilted corners uncut.
@export var fan_pad: MarginContainer
@export var fan: HBoxContainer
@export var count_label: Label
@export var checker_face: Avatar
@export var checker_name: Label
## The scroll the block lives in, to know when it is on screen. Defaults to the viewport.
@export var watch_window: Control
@export_group("Fan")
## Distance between the left edges of neighbouring cards (design px): wide enough to leave each rank and small suit open.
@export var card_step: float = 46.0
## Turn between neighbouring cards, degrees.
@export var tilt_deg: float = 7.0
## Largest turn of an outermost card, degrees: a long packet fans flatter. The fan's margins and slot height leave room for it.
@export var max_tilt_deg: float = 8.0
## Radius of the arc the cards' bottoms follow (design px): outer cards sit a little lower.
@export var fan_radius: float = 260.0
## Widest the fan's window grows before it scrolls (design px).
@export var max_fan_width: float = 300.0
@export_group("Reveal")
## Opacity of a card still lying face down, before the block is first seen.
@export_range(0.0, 1.0) var waiting_alpha: float = 0.95
## Process frames to wait after building, so the screen's layout settles before the on-screen check.
@export var settle_frames: int = 2
## Height of the fan (design px) that must be on screen to start the turns.
@export var reveal_visible_px: float = 80.0
## Pause after the block first comes into view, before the first card turns.
@export var reveal_delay_sec: float = 0.1
## One card's turn from back to face.
@export var flip_sec: float = 0.36
## Delay between neighbouring cards turning.
@export var flip_stagger_sec: float = 0.06
## Longest the row of turns may be spread over: a long packet turns quicker one after another.
@export var max_stagger_sec: float = 0.4

var _shown_key: String = ""
var _picked: Control
## Face-down cards waiting for the block to come into view.
var _waiting: Array[Control] = []
var _flips: Array[Tween] = []
var _settle_left: int = 0


func _ready() -> void:
	set_process(false)
	fan.resized.connect(_center_picked, CONNECT_DEFERRED)
	fan_scroll.get_h_scroll_bar().changed.connect(_center_picked, CONNECT_DEFERRED)


## `people` = {author: {avatar, name}, checker: {avatar, name}}. The same moment again changes nothing.
func show_moment(moment: Dictionary, people: Dictionary) -> void:
	var key := JSON.stringify(moment)
	if key == _shown_key:
		return
	_shown_key = key
	var packet: Array = moment.get("packet", [])
	var pick := int(moment.get("pick", 0))
	var rank := int(moment.get("rank", 0))
	claim_label.text = "%s × %d" % [Cards.label(rank), packet.size()]
	var author: Dictionary = people.get("author", {})
	var checker: Dictionary = people.get("checker", {})
	author_face.setup(int(author.get("avatar", 0)), str(author.get("name", "")))
	_set_name(author_name, str(author.get("name", "")))
	checker_face.setup(int(checker.get("avatar", 0)), str(checker.get("name", "")))
	_set_name(checker_name, str(checker.get("name", "")))
	count_label.text = str(int(moment.get("taken", 0)))
	_build_fan(packet, pick)
	show()
	_settle_left = settle_frames
	set_process(not _waiting.is_empty())


func clear() -> void:
	_shown_key = ""
	_stop_flips()
	_waiting.clear()
	set_process(false)
	hide()


func _process(_delta: float) -> void:
	if _waiting.is_empty():
		set_process(false)
		return
	if _settle_left > 0:
		_settle_left -= 1
		return
	if not _on_screen():
		return
	set_process(false)
	_turn_over()


func _build_fan(packet: Array, pick: int) -> void:
	_stop_flips()
	_waiting.clear()
	for child in fan.get_children():
		fan.remove_child(child)
		child.queue_free()
	_picked = null
	var count := packet.size()
	var step := tilt_deg
	if count > 1:
		step = minf(tilt_deg, max_tilt_deg / ((count - 1) * 0.5))
	var middle := (count - 1) * 0.5
	var card_width := 0.0
	var slot_height := 0.0
	for i in count:
		var item := card_scene.instantiate() as Control
		fan.add_child(item)
		var face := item.get_node("Face") as CardFace
		face.card = int(packet[i])
		card_width = face.size.x
		slot_height = item.custom_minimum_size.y
		var checked := i == pick
		item.get_node("Glow").visible = checked
		item.get_node("Lens").visible = checked
		face.visible = checked
		(item.get_node("Back") as Control).visible = not checked
		# The last card is the only one shown whole: its slot holds the full card width.
		item.custom_minimum_size.x = card_step if i < count - 1 else card_width
		_fan_out(item, (i - middle) * step)
		if checked:
			_picked = item
		else:
			item.modulate.a = waiting_alpha
			_waiting.append(item)
	var margins := fan_pad.get_theme_constant("margin_left") + fan_pad.get_theme_constant("margin_right")
	var content := margins + maxi(0, count - 1) * card_step + card_width
	var wide := content > max_fan_width
	var bar := fan_scroll.get_h_scroll_bar().get_combined_minimum_size().y if wide else 0.0
	var pads := fan_pad.get_theme_constant("margin_top") + fan_pad.get_theme_constant("margin_bottom")
	fan_scroll.custom_minimum_size = Vector2(minf(content, max_fan_width), slot_height + pads + bar)
	_center_picked.call_deferred()


## Turns every part of one card slot by `degrees` around the card's bottom centre and lowers it on the arc.
## The slot itself stays upright: the row container would reset its rotation.
func _fan_out(item: Control, degrees: float) -> void:
	var face := item.get_node("Face") as Control
	var pivot := face.position + Vector2(face.size.x * 0.5, face.size.y)
	var drop := fan_radius * (1.0 - cos(deg_to_rad(degrees)))
	for part in item.get_children():
		if part is Control:
			var control := part as Control
			control.pivot_offset = pivot - control.position
			control.rotation_degrees = degrees
			control.position.y += drop


func _turn_over() -> void:
	var gap := flip_stagger_sec
	if _waiting.size() > 1:
		gap = minf(flip_stagger_sec, max_stagger_sec / (_waiting.size() - 1))
	for i in _waiting.size():
		_flips.append(_flip(_waiting[i], reveal_delay_sec + i * gap))
	_waiting.clear()


## Back narrows to its centre line while the card comes to full light, then the face opens from it.
func _flip(item: Control, delay: float) -> Tween:
	var back := item.get_node("Back") as Control
	var face := item.get_node("Face") as Control
	var half := flip_sec * 0.5
	var tween := create_tween()
	tween.tween_interval(delay)
	tween.tween_property(back, "scale:x", 0.0, half).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
	tween.parallel().tween_property(item, "modulate:a", 1.0, half)
	tween.tween_callback(func() -> void:
		back.hide()
		face.scale.x = 0.0
		face.show())
	tween.tween_property(face, "scale:x", 1.0, half).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	return tween


func _stop_flips() -> void:
	for tween in _flips:
		if tween != null and tween.is_valid():
			tween.kill()
	_flips.clear()


## Wait until the cards themselves are visible inside the results scroll.
func _on_screen() -> bool:
	if not is_visible_in_tree():
		return false
	var rect := fan_scroll.get_global_rect()
	if rect.size.x <= 0.0 or rect.size.y <= 0.0:
		return false
	var window := get_viewport().get_visible_rect()
	if watch_window != null:
		window = window.intersection(watch_window.get_global_rect())
	var seen := rect.intersection(window)
	return seen.size.x > 0.0 and seen.size.y >= reveal_visible_px


## A long packet scrolls so the checked card sits in the middle of the window.
func _center_picked() -> void:
	if _picked == null or not is_instance_valid(_picked) or not is_inside_tree():
		return
	var face := _picked.get_node("Face") as Control
	var middle := _picked.global_position.x + face.position.x + face.size.x * 0.5 \
		- fan_scroll.global_position.x + fan_scroll.scroll_horizontal
	fan_scroll.scroll_horizontal = int(maxf(0.0, middle - fan_scroll.size.x * 0.5))


func _set_name(label: Label, given: String) -> void:
	var text := tr(given)
	label.tooltip_text = text
	var font := label.get_theme_font("font")
	var font_size := label.get_theme_font_size("font_size")
	label.text = text
	for length in range(text.length() - 1, -1, -1):
		if font.get_string_size(label.text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x <= label.custom_minimum_size.x:
			return
		label.text = text.left(length) + "…"
