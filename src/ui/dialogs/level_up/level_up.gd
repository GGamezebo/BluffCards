class_name LevelUp
extends Control

## «Новый уровень»: the emblem with the level opens with a flash, then the reward appears (portrait before a night
## city, its name) and the actions. Three shapes of one window: no reward (only «Дальше»), one reward, several with a
## choice of tokens. Without a level (`level` 0) the same window says «Новые награды». It knows no server and no kinds
## of rewards: the owner passes words and answers `ev_apply` with `close()` or `fail()`. Leaning the phone moves only
## the city. Look: level_up.tscn, art `assets/art/noir/level_up/` (`gen_level_up_art.py`, sizes of the approved mock).

## The number (or the fan) of the emblem appears: the one sound of the window.
signal ev_accent
## Only the selected preview counts as seen, once per window.
signal ev_shown(keys: Array[String])
## The main button of a reward that can be put on.
signal ev_apply(key: String)
## Closed without putting anything on.
signal ev_later
signal ev_closed

## The shared lean of the device; watched only while the window is on screen.
@export var tilt: Tilt
## Path of the city at a full lean, design px; its picture has that much to spare (`CITY_MARGIN` 20 × 12 of the mock).
@export var city_shift: Vector2 = Vector2(14.0, 9.0)
@export var token_scene: PackedScene
@export_group("Nodes")
@export var scrim: Control
@export var stage: Control
@export var center: Control
@export var card: Control
@export var title: Label
@export var glow: Control
@export var rays: Control
@export var sparks: Control
## The same sparks once more: they fly out and die.
@export var burst: Control
@export var wing_left: Control
@export var wing_right: Control
@export var emblem: Control
@export var rim: CanvasItem
@export var flash: Control
@export var number: Label
@export var emblem_fan: Control
@export var divider: Control
@export var reward: Control
## Air over «Дальше» when there is no reward.
@export var gap: Control
@export var scene_art: Control
@export var city: Control
@export var person: Control
@export var portrait: Portrait
## Stands in for the scene with the portrait when a reward brings its own picture.
@export var picture: TextureRect
## Where a reward shows itself at work.
@export var preview_box: Control
@export var words: Control
@export var caption: Label
@export var reward_name: Label
## The row of tokens, kept off the frame by its margins.
@export var choice: Control
@export var strip: ScrollContainer
@export var tokens: Container
@export var actions: Control
@export var primary: Button
@export var later: Button
@export var error: Label
## Takes every tap while the window appears: a tap finishes it and presses nothing.
@export var catcher: Control
@export_group("Words")
@export var next_text: String = "Дальше"
@export var saving_text: String = "Сохраняем…"
@export var retry_text: String = "Повторить"
## Looks of the reward's name from the largest: the first one that fits its box in two lines is taken.
@export var name_looks: Array[StringName] = [&"NoirLevelUpReward", &"NoirLevelUpRewardMid", &"NoirLevelUpRewardLong"]
@export_group("Size")
## Height of the actions with «Позже» under the main button and without it.
@export var actions_height: float = 225.6
@export var actions_height_single: float = 154.0
## The digits stand this much over the middle of the stone, as drawn in the mock.
@export var number_lift: float = 5.0
## Free space kept around the window on a small screen.
@export var margin: float = 8.0
@export_group("Feel")
## Moments of the show, seconds: the emblem, the rays, the reward. The whole = `reward_at` + `reward_sec`.
@export var emblem_at: float = 0.3
@export var number_at: float = 0.42
@export var rays_at: float = 0.7
@export var reward_at: float = 1.2
@export var reward_sec: float = 0.4
## The light swells over its rest and calms down.
@export var glow_peak: float = 1.9
@export var close_sec: float = 0.16

var _rewards: Array[Dictionary] = []
var _picked: int = 0
var _tween: Tween
var _closing: Tween
## [object, property, value at rest] of everything the show moves.
var _rests: Array[Array] = []
var _accented: bool = false
var _told: Dictionary[String, bool] = {}
var _saving: bool = false


func _ready() -> void:
	visibility_changed.connect(_watch)
	_watch()
	resized.connect(_fit)
	card.resized.connect(_fit)
	catcher.gui_input.connect(_on_catcher)
	primary.pressed.connect(_on_primary)
	later.pressed.connect(_leave)


func _exit_tree() -> void:
	_kill()
	if tilt != null:
		tilt.watch(self, false)


func _process(_delta: float) -> void:
	_lean()


## `rewards`: {key, level, caption, words, action ("" = nothing to put on), sign (Texture2D of its token), picture
## (Texture2D in place of the portrait, or null), preview (PackedScene with `setup(key, portrait_id)` in place of both,
## or null)}, the last one is shown first. `level` 0 = rewards without a new level.
func open(heading: String, level: int, portrait_id: int, rewards: Array[Dictionary]) -> void:
	if not is_inside_tree():
		return
	_kill()
	_rest()
	_rewards = rewards.duplicate()
	_accented = false
	_told.clear()
	_saving = false
	title.text = heading
	number.text = str(level)
	number.visible = level > 0
	number.theme_type_variation = &"NoirLevelUpNumber" if level < 100 else &"NoirLevelUpNumberLong"
	_centre_number()
	emblem_fan.visible = level <= 0
	portrait.portrait_id = portrait_id
	reward.visible = not _rewards.is_empty()
	gap.visible = _rewards.is_empty()
	choice.visible = _rewards.size() > 1
	actions.custom_minimum_size.y = actions_height if reward.visible else actions_height_single
	_build_tokens()
	_pick(_rewards.size() - 1)
	catcher.mouse_filter = Control.MOUSE_FILTER_STOP
	catcher.show()
	get_viewport().gui_release_focus()
	modulate.a = 1.0
	show()
	_fit()
	_show_picked.call_deferred()
	_play()


func is_open() -> bool:
	return visible and _closing == null


## The window is still appearing.
func is_playing() -> bool:
	return _tween != null


## The rest of the show at once.
func finish() -> void:
	if _tween == null:
		return
	_kill()
	_rest()
	_accent()
	_tell()


## It was not saved: the same choice may be tried again or left.
func fail(message: String) -> void:
	if not is_open() or not _saving:
		return
	_saving = false
	error.text = message
	error.show()
	_show_actions()
	primary.text = retry_text


## Nothing of the show goes on after this.
func close() -> void:
	if not is_open():
		return
	_kill()
	_saving = false
	catcher.show()
	_closing = create_tween()
	_closing.tween_property(self, "modulate:a", 0.0, close_sec).set_trans(Tween.TRANS_SINE)
	_closing.tween_callback(_gone)
	ev_closed.emit()


func _gone() -> void:
	_closing = null
	hide()
	modulate.a = 1.0
	_rest()


# ------------------------------------------------------------- rewards

func _build_tokens() -> void:
	for child in tokens.get_children():
		tokens.remove_child(child)
		child.queue_free()
	if _rewards.size() < 2:
		return
	for i in _rewards.size():
		var token := token_scene.instantiate() as Button
		tokens.add_child(token)
		token.icon = _rewards[i].get("sign") as Texture2D
		token.text = "" if token.icon != null else str(int(_rewards[i].get("level", 0)))
		token.accessibility_name = str(_rewards[i].get("words", ""))
		token.pressed.connect(_preview.bind(i))


func _preview(index: int) -> void:
	if not is_open() or is_playing() or _saving:
		return
	_pick(index)
	_tell()


func _pick(index: int) -> void:
	_picked = index
	error.hide()
	for i in tokens.get_child_count():
		(tokens.get_child(i) as Button).set_pressed_no_signal(i == index)
	if index >= 0:
		var item := _rewards[index]
		caption.text = str(item.get("caption", ""))
		reward_name.text = str(item.get("words", ""))
		_fit_caption()
		_fit_name()
		picture.texture = item.get("picture") as Texture2D
	_show_preview()
	picture.visible = index >= 0 and picture.texture != null and preview_box.get_child_count() == 0
	person.visible = not picture.visible and preview_box.get_child_count() == 0
	scene_art.visible = person.visible
	_show_actions()


func _show_preview() -> void:
	for child in preview_box.get_children():
		preview_box.remove_child(child)
		child.queue_free()
	var scene: PackedScene = _rewards[_picked].get("preview") if _picked >= 0 else null
	if scene == null:
		return
	var preview := scene.instantiate() as Control
	preview_box.add_child(preview)
	preview.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	preview.call(&"setup", str(_rewards[_picked]["key"]), portrait.portrait_id)


func _action() -> String:
	return str(_rewards[_picked].get("action", "")) if _picked >= 0 else ""


func _show_actions() -> void:
	var action := _action()
	primary.disabled = _saving
	primary.text = saving_text if _saving else (action if not action.is_empty() else next_text)
	# Without anything to put on «Дальше» is already the way out; the room under it stays.
	later.visible = not action.is_empty()
	for token: Button in tokens.get_children():
		token.disabled = _saving


## A long row of tokens opens at the chosen one, once it is laid out.
func _show_picked() -> void:
	await get_tree().process_frame
	if visible and choice.visible and _picked >= 0 and _picked < tokens.get_child_count():
		strip.ensure_control_visible(tokens.get_child(_picked) as Control)


## One line that never runs over the frame: a long caption gets smaller letters.
func _fit_caption() -> void:
	caption.remove_theme_font_size_override("font_size")
	var font_size := caption.get_theme_font_size("font_size")
	var wide := caption.get_theme_font("font").get_string_size(caption.text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
	var room := caption.custom_minimum_size.x
	if wide > room:
		caption.add_theme_font_size_override("font_size", floori(font_size * room / wide))


func _fit_name() -> void:
	for look in name_looks:
		reward_name.theme_type_variation = look
		var font := reward_name.get_theme_font("font")
		var font_size := reward_name.get_theme_font_size("font_size")
		var room := reward_name.custom_minimum_size.x
		var longest := 0.0
		for word in reward_name.text.split(" "):
			longest = maxf(longest, font.get_string_size(word, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x)
		var tall := font.get_multiline_string_size(reward_name.text, HORIZONTAL_ALIGNMENT_CENTER, room, font_size).y
		if longest <= room and tall <= font.get_height(font_size) * 2.2:
			return


func _on_primary() -> void:
	if _saving or is_playing() or not is_open():
		return
	if _action().is_empty():
		_leave()
		return
	_saving = true
	error.hide()
	_show_actions()
	ev_apply.emit(str(_rewards[_picked]["key"]))


func _leave() -> void:
	if not is_open():
		return
	close()
	ev_later.emit()


# ------------------------------------------------------------- input

func _on_catcher(event: InputEvent) -> void:
	var tap := event as InputEventMouseButton
	if tap == null or tap.button_index != MOUSE_BUTTON_LEFT:
		return
	accept_event()
	if tap.pressed:
		finish()
	elif not is_playing() and is_open():
		catcher.hide()


## The screen below must not hear any key while the window is over it.
func _unhandled_input(event: InputEvent) -> void:
	if not visible:
		return
	if event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		if is_playing():
			finish()
			catcher.hide()
		else:
			_leave()
	elif event.is_action_pressed("ui_accept"):
		get_viewport().set_input_as_handled()
		if is_playing():
			finish()
			catcher.hide()
		else:
			_on_primary()


# ------------------------------------------------------------- show

func _play() -> void:
	_tween = create_tween().set_parallel()
	_from(scrim, "modulate:a", 0.0, 0.0, 0.3, Tween.TRANS_SINE)
	_from(center, "modulate:a", 0.0, 0.04, 0.22, Tween.TRANS_SINE)
	_from(center, "scale", Vector2.ONE * 0.93, 0.0, 0.34, Tween.TRANS_CUBIC)
	_from(title, "modulate:a", 0.0, 0.14, 0.24, Tween.TRANS_SINE)
	_from(title, "scale", Vector2.ONE * 0.94, 0.14, 0.34, Tween.TRANS_CUBIC)

	_from(emblem, "modulate:a", 0.0, emblem_at, 0.1, Tween.TRANS_SINE)
	_from(emblem, "scale", Vector2.ONE * 0.34, emblem_at, 0.4, Tween.TRANS_BACK)
	for face: Control in [number, emblem_fan]:
		_from(face, "modulate:a", 0.0, number_at, 0.1, Tween.TRANS_SINE)
		_from(face, "scale", Vector2.ONE * 1.7, number_at, 0.26, Tween.TRANS_CUBIC)
	_tween.tween_callback(_accent).set_delay(number_at)
	flash.show()
	flash.modulate.a = 0.0
	flash.scale = Vector2.ONE * 0.4
	_tween.tween_property(flash, "scale", Vector2.ONE * 1.5, 0.42).set_delay(emblem_at + 0.04).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	_tween.tween_property(flash, "modulate:a", 1.0, 0.09).set_delay(emblem_at + 0.04)
	_tween.tween_property(flash, "modulate:a", 0.0, 0.32).set_delay(emblem_at + 0.15).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)

	var side := Vector2(34.0, 0.0)
	for wing: Control in [wing_left, wing_right]:
		_from(wing, "modulate:a", 0.0, 0.5, 0.2, Tween.TRANS_SINE)
		_from(wing, "position", wing.position + (side if wing == wing_left else -side), 0.5, 0.36, Tween.TRANS_CUBIC)
	_from(glow, "scale", Vector2.ONE * 0.8, emblem_at + 0.1, 0.5, Tween.TRANS_CUBIC)
	_remember(glow, "modulate")
	glow.modulate = Color(0, 0, 0)
	_tween.tween_property(glow, "modulate", Color(glow_peak, glow_peak, glow_peak), 0.4).set_delay(emblem_at + 0.12).set_trans(Tween.TRANS_SINE)
	_tween.tween_property(glow, "modulate", Color.WHITE, 0.55).set_delay(emblem_at + 0.52).set_trans(Tween.TRANS_SINE)

	_from(rays, "scale", Vector2.ONE * 0.5, rays_at, 0.42, Tween.TRANS_CUBIC)
	_from(rays, "rotation", -0.07, rays_at, 0.5, Tween.TRANS_CUBIC)
	_remember(rays, "modulate")
	rays.modulate = Color(0, 0, 0)
	_tween.tween_property(rays, "modulate", Color(2.0, 1.9, 1.7), 0.16).set_delay(rays_at)
	_tween.tween_property(rays, "modulate", Color.WHITE, 0.34).set_delay(rays_at + 0.16).set_trans(Tween.TRANS_SINE)
	_from(sparks, "scale", Vector2.ONE * 0.45, rays_at + 0.02, 0.5, Tween.TRANS_CUBIC)
	_from(sparks, "modulate", Color(0, 0, 0), rays_at + 0.02, 0.2, Tween.TRANS_SINE)
	burst.show()
	burst.scale = Vector2.ONE * 0.4
	burst.modulate = Color(0, 0, 0)
	_tween.tween_property(burst, "scale", Vector2.ONE * 1.32, 0.85).set_delay(rays_at - 0.1).set_trans(Tween.TRANS_QUINT).set_ease(Tween.EASE_OUT)
	_tween.tween_property(burst, "modulate", Color(1.6, 1.5, 1.3), 0.1).set_delay(rays_at - 0.1)
	_tween.tween_property(burst, "modulate", Color(0, 0, 0), 0.55).set_delay(rays_at + 0.15).set_trans(Tween.TRANS_SINE)
	_from(divider, "scale", Vector2(0.0, 1.0), 0.92, 0.36, Tween.TRANS_CUBIC)
	_from(divider, "modulate:a", 0.0, 0.92, 0.14, Tween.TRANS_SINE)

	_from(rim, "material:shader_parameter/way", 0.0, 0.78, 0.6, Tween.TRANS_SINE)
	for item: Control in [scene_art, person, picture, preview_box]:
		_from(item, "modulate:a", 0.0, reward_at if item != person else reward_at + 0.04, reward_sec - 0.04, Tween.TRANS_SINE)
	if reward.visible:
		_from(reward_name, "self_modulate", Color(1.35, 1.16, 0.68), reward_at + 0.18, 0.32, Tween.TRANS_SINE)
	_from(words, "modulate:a", 0.0, reward_at + 0.1, reward_sec - 0.1, Tween.TRANS_SINE)
	_from(words, "position", words.position + Vector2(18.0, 0.0), reward_at + 0.06, reward_sec - 0.06, Tween.TRANS_CUBIC)
	_from(choice, "modulate:a", 0.0, reward_at + 0.12, reward_sec - 0.12, Tween.TRANS_SINE)
	_from(actions, "modulate:a", 0.0, reward_at + 0.12, reward_sec - 0.12, Tween.TRANS_SINE)
	_tween.chain().tween_callback(_end)


## `property` comes from this value to where the scene has it.
func _from(object: Object, property: NodePath, value: Variant, at: float, sec: float, trans: Tween.TransitionType) -> void:
	_remember(object, property)
	var rest: Variant = _rests.back()[2]
	object.set_indexed(property, value)
	_tween.tween_property(object, property, rest, sec).from(value).set_delay(at).set_trans(trans).set_ease(Tween.EASE_OUT)


func _remember(object: Object, property: NodePath) -> void:
	_rests.append([object, property, object.get_indexed(property)])


func _end() -> void:
	_tween = null
	_rest()
	_accent()
	_tell()
	if not Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT):
		catcher.hide()


func _rest() -> void:
	for item in _rests:
		(item[0] as Object).set_indexed(item[1], item[2])
	_rests.clear()
	flash.hide()
	burst.hide()


func _kill() -> void:
	if _tween != null:
		_tween.kill()
		_tween = null
	if _closing != null:
		_closing.kill()
		_closing = null


func _accent() -> void:
	if not _accented:
		_accented = true
		ev_accent.emit()


func _tell() -> void:
	if _picked < 0:
		return
	var key := str(_rewards[_picked]["key"])
	if _told.has(key):
		return
	_told[key] = true
	var keys: Array[String] = [key]
	ev_shown.emit(keys)


# ------------------------------------------------------------- place

func _lean() -> void:
	city.offset_transform_position = -tilt.lean * city_shift


func _watch() -> void:
	var on := tilt != null and is_visible_in_tree()
	set_process(on)
	if tilt != null:
		tilt.watch(self, on)
	if on:
		_lean()


## The ink of the digits, not their line, stands in the middle of the stone: serifs of different devices sit
## differently in the line.
func _centre_number() -> void:
	var font := number.get_theme_font("font")
	var font_size := number.get_theme_font_size("font_size")
	var fonts := font.get_rids()
	if fonts.is_empty():
		return
	var server := TextServerManager.get_primary_interface()
	var glyph := server.font_get_glyph_index(fonts[0], font_size, "0".unicode_at(0), 0)
	var at := Vector2i(font_size, 0)
	server.font_render_glyph(fonts[0], at, glyph)
	var top := server.font_get_glyph_offset(fonts[0], at, glyph).y
	var line := TextLine.new()
	line.add_string(number.text, font, font_size)
	var tall := server.font_get_glyph_size(fonts[0], at, glyph).y
	if tall > 0.0:
		number.position.y = emblem.pivot_offset.y - line.get_line_ascent() - top - tall * 0.5 - number_lift
		number.pivot_offset.y = emblem.pivot_offset.y - number.position.y


## The whole window inside the safe part of the screen: smaller when it must be, never stretched.
func _fit() -> void:
	if not is_inside_tree():
		return
	var room := Rect2(Vector2.ZERO, size)
	if OS.has_feature("mobile"):
		var safe := DisplayServer.get_display_safe_area()
		var window := DisplayServer.window_get_size()
		if safe.has_area() and window.x > 0 and window.y > 0:
			var ratio := size / Vector2(window)
			room = room.intersection(Rect2(Vector2(safe.position) * ratio, Vector2(safe.size) * ratio))
	var need := card.get_combined_minimum_size() + Vector2.ONE * margin * 2.0
	var by := minf(1.0, minf(room.size.x / need.x, room.size.y / need.y))
	stage.size = room.size
	stage.position = room.position
	stage.pivot_offset = room.size * 0.5
	stage.scale = Vector2.ONE * by
