@tool
class_name TitleDialog
extends ModalDialog

## The titles the player owns and «Без титула»; the mark stands at the one the others see. A tap asks the
## owner to save it, the dialog goes away only when the owner closes it on the server's word.

signal ev_chosen(title_id: String)

@export var tile_scene: PackedScene
var _waiting := false
var _user: String = ""


func open_titles(profile: PlayerProfile) -> void:
	for child in content.get_children():
		content.remove_child(child)
		child.queue_free()
	var shown := profile.shown_title()
	var ids := profile.owned_titles()
	ids.append("")
	for id in ids:
		var tile := tile_scene.instantiate() as Tile
		content.add_child(tile)
		tile.setup(id, "Без титула" if id.is_empty() else PlayerProfile.title_name(id), "", "✓" if id == shown else "", id == shown)
		tile.ev_tile_pressed.connect(_choose.bind(tile, id == shown and not profile.title_auto))
	_waiting = false
	_user = profile.user_id
	open_dialog("Титул")


## Another account has signed in: these are not its titles.
func follow(profile: PlayerProfile) -> void:
	if visible and profile.user_id != _user:
		close()


## It was not saved: the player may try again.
func release() -> void:
	_waiting = false
	if not visible:
		return
	for tile: Tile in content.get_children():
		tile.disabled = false
		tile.badge = "✓" if tile.selected else ""


func _choose(id: String, tile: Tile, same: bool) -> void:
	if _waiting:
		return
	if same:
		close()
		return
	_waiting = true
	for other: Tile in content.get_children():
		other.disabled = true
	tile.badge = "…"
	ev_chosen.emit(id)
