@tool
class_name AvatarDialog
extends ModalDialog

## The picture of the player's character: every face of the club. A tap tries one on, the gold button asks
## the owner to save it; the dialog goes away only when the owner closes it on the server's word.

signal ev_chosen(avatar: int)

@export var tile_scene: PackedScene
@export var scroll: ScrollContainer
@export var grid: GridContainer
## Faces in the atlas (the same number as `AVATAR_CHOICE` of the server).
@export var count: int = 72
## Room for the head, the button and the air around the panel, px.
@export var around: float = 380.0
@export var min_height: float = 320.0
@export var max_height: float = 900.0
var _waiting := false
var _user: String = ""
var _current: int = 0
var _picked: int = 0


func _ready() -> void:
	super()
	if Engine.is_editor_hint():
		return
	resized.connect(_fit)
	ev_primary.connect(_confirm)


func open_avatars(profile: PlayerProfile) -> void:
	if grid.get_child_count() == 0:
		for id in count:
			var tile := tile_scene.instantiate() as AvatarTile
			grid.add_child(tile)
			tile.setup(id)
			tile.ev_picked.connect(_pick)
	_user = profile.user_id
	_waiting = false
	_current = posmod(profile.avatar, count)
	_fit()
	open_dialog("Ваш персонаж", "", "Выбрать")
	_pick(_current)
	# The grid gets its size a frame later.
	await get_tree().process_frame
	if visible and grid.get_child_count() > _picked:
		scroll.ensure_control_visible(grid.get_child(_picked) as Control)


## Another account has signed in: it has its own face.
func follow(profile: PlayerProfile) -> void:
	if visible and profile.user_id != _user:
		close()


## It was not saved: the player may try again.
func release() -> void:
	_waiting = false
	if visible:
		_show()


func _pick(id: int) -> void:
	if not _waiting:
		_picked = id
	_show()


func _confirm() -> void:
	if _waiting:
		return
	if _picked == _current:
		close()
		return
	_waiting = true
	_show()
	ev_chosen.emit(_picked)


func _show() -> void:
	for tile: AvatarTile in grid.get_children():
		tile.choose(tile.avatar == _picked)
	primary_button.disabled = _waiting
	primary_button.text = tr("Сохраняем…") if _waiting else tr("Готово") if _picked == _current else tr("Выбрать")


func _fit() -> void:
	scroll.custom_minimum_size.y = clampf(size.y - around, min_height, max_height)
