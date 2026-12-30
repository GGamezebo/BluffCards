@tool
class_name AvatarDialog
extends ModalDialog

## The picture of the player's character: every face of the club. A tap tries one on, the gold button asks
## the owner to save it; the dialog goes away only when the owner closes it on the server's word.

signal ev_chosen(avatar: int, request: RefCounted)

@export var tile_scene: PackedScene
@export var scroll: ScrollContainer
@export var grid: GridContainer
## Faces in the atlas (the same number as `AVATAR_CHOICE` of the server).
@export var count: int = 72
## Room for the head, the button and the air around the panel, px.
@export var around: float = 380.0
@export var min_height: float = 320.0
@export var max_height: float = 900.0
var _request: RefCounted
var _user: String = ""
var _current: int = 0
var _picked: int = 0


func _ready() -> void:
	super()
	if Engine.is_editor_hint():
		return
	resized.connect(_fit)
	ev_primary.connect(_confirm)
	ev_closed.connect(func() -> void: _request = null)


func open_avatars(profile: PlayerProfile) -> void:
	if grid.get_child_count() == 0:
		for id in count:
			var tile := tile_scene.instantiate() as AvatarTile
			grid.add_child(tile)
			tile.setup(id)
			tile.ev_picked.connect(_pick)
	_user = profile.user_id
	_request = null
	_current = profile.avatar if profile.avatar == 1001 else posmod(profile.avatar, count)
	_fit()
	open_dialog("Ваш персонаж", "", "Выбрать")
	_pick(_current)
	# The grid gets its size a frame later.
	await get_tree().process_frame
	if visible and grid.get_child_count() > _picked:
		scroll.ensure_control_visible(grid.get_child(_picked) as Control)


## Another account has signed in: it has its own face.
func follow(profile: PlayerProfile) -> void:
	if not visible:
		return
	if profile.user_id != _user:
		close()
		return
	# A refresh can confirm a save whose reply was lost. Keep the preview.
	var current := profile.avatar if profile.avatar == 1001 else posmod(profile.avatar, count)
	if current != _current:
		_current = current
		_show()


func saved(request: RefCounted) -> void:
	if request != null and request == _request:
		close()


## It was not saved: the player may try again.
func release(request: RefCounted) -> bool:
	if request == null or request != _request:
		return false
	_request = null
	_show()
	return true


func _pick(id: int) -> void:
	if _request == null:
		_picked = id
	_show()


func _confirm() -> void:
	if _request != null:
		return
	if _picked == _current:
		close()
		return
	_request = RefCounted.new()
	_show()
	ev_chosen.emit(_picked, _request)


func _show() -> void:
	for tile: AvatarTile in grid.get_children():
		tile.choose(tile.avatar == _picked)
	primary_button.disabled = _request != null
	primary_button.text = tr("Сохраняем…") if primary_button.disabled else tr("Готово") if _picked == _current else tr("Выбрать")


func _fit() -> void:
	scroll.custom_minimum_size.y = clampf(size.y - around, min_height, max_height)
