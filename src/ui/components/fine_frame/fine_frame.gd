@tool
class_name FineFrame
extends Control

## A painted 9-slice frame sharper than the design size: the picture holds `density` px per px of the
## interface, so thin gold lines stay thin and crisp on a phone. A style box would draw it 1 : 1, too large.
## Lies over the whole box of its parent (behind the text of a button: `show_behind_parent`).

@export var texture: Texture2D:
	set(value):
		texture = value
		_place()
## Corner of the picture that is never stretched, px of the picture.
@export var corner: int = 40:
	set(value):
		corner = value
		_place()
## Px of the picture per px of the interface.
@export var density: float = 1.893
## Room for the shadow around the frame, px of the interface.
@export var pad: float = 4.2
@export var patch: NinePatchRect


func _ready() -> void:
	resized.connect(_place)
	_place()


func _place() -> void:
	if patch == null:
		return
	patch.texture = texture
	patch.patch_margin_left = corner
	patch.patch_margin_top = corner
	patch.patch_margin_right = corner
	patch.patch_margin_bottom = corner
	patch.scale = Vector2.ONE / density
	patch.position = -Vector2(pad, pad)
	patch.size = (size + Vector2(pad, pad) * 2.0) * density
