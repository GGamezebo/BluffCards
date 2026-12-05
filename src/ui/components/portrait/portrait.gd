@tool
class_name Portrait
extends Control

## Noir player portrait: one face of the portrait atlas (concept/charachters sheets) under the
## art-deco frame. Look lives in portrait.tscn; the script only picks the atlas cell.

## Face in the atlas; any id wraps into it (server avatar ids are small numbers).
@export var portrait_id: int = 0:
	set(value):
		portrait_id = value
		_refresh()
## Atlas grid, as cut by assets/art/portraits/cut_portraits.py.
@export var columns: int = 12
@export var cell_size: Vector2 = Vector2(192, 240)
@export var count: int = 72
@export var face: TextureRect


func _ready() -> void:
	_refresh()


func _refresh() -> void:
	if face == null or not face.texture is AtlasTexture:
		return
	var index := posmod(portrait_id, maxi(count, 1))
	var atlas := face.texture.duplicate() as AtlasTexture
	@warning_ignore("integer_division")
	atlas.region = Rect2(Vector2(index % columns, index / columns) * cell_size, cell_size)
	face.texture = atlas
