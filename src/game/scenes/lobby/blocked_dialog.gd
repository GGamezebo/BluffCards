@tool
class_name BlockedDialog
extends ModalDialog

## «Заблокированные игроки», opened from the settings: who never comes to a random table with the player, each
## with a button that takes the block off. It asks the owner for the list and for every unblock; a row goes
## away only on the server's word.

signal ev_load
signal ev_unblock(user_id: String)

@export var row_scene: PackedScene
@export var scroll: ScrollContainer
@export var list: Container
## Room for the head and the air around the panel, px.
@export var around: float = 340.0
@export var max_height: float = 720.0

var _user: String = ""


func _ready() -> void:
	super()
	if Engine.is_editor_hint():
		return
	resized.connect(_fit)
	list.minimum_size_changed.connect(_fit)
	ev_primary.connect(_load)


func open_blocked(profile: PlayerProfile) -> void:
	_user = profile.user_id
	_load()


## Another account has signed in: it has its own list.
func follow(profile: PlayerProfile) -> void:
	if visible and profile.user_id != _user:
		close()


## The answer of the server: {players} or {error}.
func show_players(data: Dictionary) -> void:
	if not visible:
		return
	if data.has("error"):
		_say("Не удалось загрузить список", "Повторить")
		return
	_clear()
	for player: Dictionary in data.get("players", []):
		var row := row_scene.instantiate() as BlockedRow
		list.add_child(row)
		row.setup(player)
		row.ev_unblock.connect(_ask.bind(row))
	_tell_count()


func unblocked(user_id: String, done: bool) -> void:
	for row: BlockedRow in list.get_children():
		if row.user_id != user_id:
			continue
		if done:
			list.remove_child(row)
			row.queue_free()
			_tell_count()
		else:
			row.button.disabled = false


func _load() -> void:
	_clear()
	_say("Загружаем…")
	ev_load.emit()


func _ask(user_id: String, row: BlockedRow) -> void:
	row.button.disabled = true
	ev_unblock.emit(user_id)


func _tell_count() -> void:
	_say("Вы никого не заблокировали" if list.get_child_count() == 0 else "С ними вы не встретитесь в случайных играх")


func _say(text: String, button: String = "") -> void:
	scroll.visible = list.get_child_count() > 0
	open_dialog("Заблокированные игроки", text, button)


func _clear() -> void:
	for row in list.get_children():
		list.remove_child(row)
		row.queue_free()


func _fit() -> void:
	scroll.custom_minimum_size.y = minf(list.get_combined_minimum_size().y, clampf(size.y - around, 200.0, max_height))
