@tool
class_name Avatar
extends Control

## Round player face in a gold rim: the head of portrait `avatar_id` from the noir portrait atlas
## (same ids as `Portrait`). Look lives in avatar.tscn (mask, portrait, rim, ring); the script only
## picks the atlas cell.

@export var avatar_id: int = 0:
	set(value):
		avatar_id = value
		_refresh()
## Kept for callers that pass a name; the face is always a portrait.
@export var display_name: String = "":
	set(value):
		display_name = value
## Gold glowing ring: the player whose turn it is.
@export var ring: bool = false:
	set(value):
		ring = value
		_refresh()
@export var dimmed: bool = false:
	set(value):
		dimmed = value
		_refresh()
## Atlas grid (as in `Portrait`): columns, cell size, portraits in it.
@export var columns: int = 12
@export var cell_size: Vector2 = Vector2(192, 240)
@export var count: int = 72
## Square crop of a cell that holds the head: offset from the cell top-left and its side.
@export var head_offset: Vector2 = Vector2(0, 6)
@export var head_side: float = 192.0
@export var mask: Panel
@export var portrait: TextureRect
@export var ring_panel: Panel


func _ready() -> void:
	_refresh()


func setup(id: int, player_name: String) -> void:
	avatar_id = id
	display_name = player_name


func _refresh() -> void:
	if portrait == null or ring_panel == null:
		return
	var atlas := portrait.texture as AtlasTexture
	if atlas != null:
		var index := posmod(avatar_id, maxi(count, 1))
		atlas = atlas.duplicate() as AtlasTexture
		@warning_ignore("integer_division")
		var cell := Vector2(index % columns, index / columns) * cell_size
		atlas.region = Rect2(cell + head_offset, Vector2(head_side, head_side))
		if avatar_id == 1001:
			atlas.atlas = preload("res://assets/art/noir/rewards/magician.png")
			atlas.region = Rect2(Vector2.ZERO, Vector2.ONE * atlas.atlas.get_width())
		else:
			atlas.atlas = preload("res://assets/art/portraits/noir_portraits.webp")
		portrait.texture = atlas
	ring_panel.visible = ring
	modulate.a = 0.45 if dimmed else 1.0
