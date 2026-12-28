class_name AvatarTile
extends Button

## One face to choose: a cell of the portrait atlas (same ids as `Portrait`), the mark at the chosen one.
## A flat picture without a mask: dozens of them scroll on a phone.

signal ev_picked(avatar: int)

## Atlas grid shared with Portrait.
@export var columns: int = 12
@export var cell_size: Vector2 = Vector2(192, 240)
@export var face: TextureRect
@export var mark: Control
var avatar: int = 0


func _ready() -> void:
	pressed.connect(func() -> void: ev_picked.emit(avatar))


func setup(id: int) -> void:
	avatar = id
	var atlas := face.texture.duplicate() as AtlasTexture
	@warning_ignore("integer_division")
	atlas.region = Rect2(Vector2(id % columns, id / columns) * cell_size, cell_size)
	face.texture = atlas
	accessibility_name = tr("Персонаж %d") % (id + 1)


func choose(on: bool) -> void:
	set_pressed_no_signal(on)
	mark.visible = on
