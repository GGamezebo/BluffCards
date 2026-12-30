class_name PathPreview
extends Control

## A prize of the path looked at closely: a title beside the portrait and the name of the player, a reaction at work.
## Everything here is local; only the main button asks the owner (`ev_apply`), who answers with `close()` or `fail()`.
## A tap beside the card, the round arrow and «Закрыть» leave without changing anything.

## `on` false = take it off.
signal ev_apply(prize: Dictionary, on: bool)
signal ev_closed

@export var tilt: Tilt
@export var city_shift: Vector2 = Vector2(9.0, 5.0)
@export var token_scene: PackedScene
@export_group("Nodes")
@export var scrim: Control
@export var card: Control
@export var frame: TextureRect
## The card without and with the choice of several prizes.
@export var frame_one: Texture2D
@export var frame_many: Texture2D
@export var back: Button
@export var kind_label: Label
@export var portrait_scene: Control
@export var city: Control
@export var portrait: Portrait
@export var owner_name: Label
@export var picture: TextureRect
@export var preview_box: Control
@export var title: Label
@export var status: PathStatus
@export var status_label: Label
@export var choice: Control
@export var tokens: Container
@export var error: Label
@export var primary: Button
@export var later: Button
@export_group("Words")
@export var saving_text: String = "Сохраняем…"
@export var retry_text: String = "Повторить"
@export var locked_text: String = "Откроется на уровне %d"
@export var waiting_text: String = "Награда уже в пути"
@export var worn_text: String = "Выбран"
@export var failed_text: String = "Не сохранилось. Попробуйте ещё раз"
@export var title_looks: Array[StringName] = [&"NoirPathPreviewName", &"NoirPathPreviewNameLong"]
@export var margin: float = 10.0
@export var fade_sec: float = 0.16

var _prizes: Array = []
var _picked: int = 0
var _can_apply: bool = false
var _saving: bool = false
var _tween: Tween


func _ready() -> void:
	visibility_changed.connect(_watch)
	resized.connect(_fit)
	scrim.gui_input.connect(_on_scrim)
	back.pressed.connect(leave)
	later.pressed.connect(leave)
	primary.pressed.connect(_on_primary)
	_watch()


func _exit_tree() -> void:
	if tilt != null:
		tilt.watch(self, false)


func _process(_delta: float) -> void:
	city.offset_transform_position = -tilt.lean * city_shift


func is_open() -> bool:
	return visible and not _prizes.is_empty()


## `can_apply` = the server lets the player choose.
func open(prizes: Array, portrait_id: int, player: String, can_apply: bool) -> void:
	_prizes = prizes
	_can_apply = can_apply
	_saving = false
	portrait.portrait_id = portrait_id
	owner_name.text = player
	_build_tokens(prizes)
	_pick(0)
	_fit()
	show()
	_fade(1.0)


func _build_tokens(prizes: Array) -> void:
	for child in tokens.get_children():
		tokens.remove_child(child)
		child.queue_free()
	choice.visible = prizes.size() > 1
	if choice.visible:
		for i in prizes.size():
			var token := token_scene.instantiate() as PathToken
			tokens.add_child(token)
			token.setup(prizes[i])
			token.pressed.connect(_choose.bind(i))
	frame.texture = frame_many if choice.visible else frame_one
	card.size.y = frame.texture.get_height() * card.size.x / frame.texture.get_width()


## Follow the prize by its stable key even when the inventory changes the display order.
func refresh(prizes: Array, can_apply: bool) -> void:
	if not is_open():
		return
	var key := shown_key()
	var index := prizes.find_custom(func(item: Dictionary) -> bool: return item["key"] == key)
	if index < 0:
		close()
		return
	_can_apply = can_apply
	var resized_list := prizes.size() != _prizes.size()
	var changed: bool = index != _picked or prizes[index]["words"] != _prizes[_picked]["words"]
	_prizes = prizes
	if resized_list:
		_build_tokens(prizes)
	else:
		for i in tokens.get_child_count():
			(tokens.get_child(i) as PathToken).setup(prizes[i])
	if resized_list or changed:
		_pick(index)
		_fit()
	else:
		_show_state()


func shown_key() -> String:
	return str(_prizes[_picked]["key"]) if not _prizes.is_empty() else ""


func fail() -> void:
	if not is_open() or not _saving:
		return
	_saving = false
	error.text = failed_text
	error.show()
	_show_state()
	primary.text = retry_text


## By the player's hand. Closing never applies anything.
func leave() -> void:
	close()


func close() -> void:
	if not is_open():
		return
	_saving = false
	_prizes = []
	for child in preview_box.get_children():
		child.queue_free()
	_fade(0.0)
	_tween.tween_callback(hide)
	ev_closed.emit()


func _fade(to: float) -> void:
	if _tween != null:
		_tween.kill()
	_tween = create_tween()
	_tween.tween_property(self, "modulate:a", to, fade_sec).from(1.0 - to).set_trans(Tween.TRANS_SINE)


func _choose(index: int) -> void:
	if is_open() and not _saving:
		_pick(index)


func _pick(index: int) -> void:
	_picked = index
	error.hide()
	for i in tokens.get_child_count():
		(tokens.get_child(i) as PathToken).set_pressed_no_signal(i == index)
	var prize: Dictionary = _prizes[index]
	var look := prize["look"] as RewardLook
	kind_label.text = tr(look.kind_name)
	title.text = prize["words"]
	PathRow.fit(title, title_looks, title.size.x)
	for child in preview_box.get_children():
		preview_box.remove_child(child)
		child.queue_free()
	portrait_scene.visible = look.on_portrait
	owner_name.visible = look.on_portrait
	picture.visible = not look.on_portrait and look.preview == null
	picture.texture = prize["picture"]
	if not look.on_portrait and look.preview != null:
		var preview := look.preview.instantiate() as Control
		preview_box.add_child(preview)
		preview.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		preview.call(&"setup", str(prize["key"]), portrait.portrait_id)
	_show_state()


func _show_state() -> void:
	var prize: Dictionary = _prizes[_picked]
	var look := prize["look"] as RewardLook
	var state: PlayerPath.State = prize["state"]
	status.show_state(state if state != PlayerPath.State.IDLE else PlayerPath.State.WAITING)
	status.visible = status.texture != null
	match state:
		PlayerPath.State.LOCKED:
			status_label.text = tr(locked_text) % int(prize["level"])
		PlayerPath.State.WAITING:
			status_label.text = waiting_text
		PlayerPath.State.WORN:
			status_label.text = worn_text
		_:
			status_label.text = look.note
	primary.text = saving_text if _saving else _action()
	primary.visible = not primary.text.is_empty()
	primary.disabled = _saving
	later.visible = not primary.visible
	for token: PathToken in tokens.get_children():
		token.disabled = _saving


## The word of the main button, "" = nothing to do with this prize.
func _action() -> String:
	var look := _prizes[_picked]["look"] as RewardLook
	if not _can_apply or not look.has_slot():
		return ""
	match _prizes[_picked]["state"]:
		PlayerPath.State.IDLE:
			return look.action
		PlayerPath.State.WORN:
			return look.action_off
	return ""


func _on_primary() -> void:
	if not is_open() or _saving or _action().is_empty():
		return
	var on: bool = _prizes[_picked]["state"] == PlayerPath.State.IDLE
	_saving = true
	error.hide()
	_show_state()
	ev_apply.emit(_prizes[_picked], on)


func _on_scrim(event: InputEvent) -> void:
	var tap := event as InputEventMouseButton
	if tap != null and tap.button_index == MOUSE_BUTTON_LEFT and not tap.pressed:
		leave()


func _watch() -> void:
	var on := tilt != null and is_visible_in_tree()
	set_process(on)
	if tilt != null:
		tilt.watch(self, on)


## Whole on any screen, never larger than drawn.
func _fit() -> void:
	var by := minf(1.0, minf((size.x - margin * 2.0) / card.size.x, (size.y - margin * 2.0) / card.size.y))
	card.scale = Vector2.ONE * by
	card.position = (size - card.size * by) * 0.5
