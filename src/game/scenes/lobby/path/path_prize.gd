class_name PathPrize
extends Control

## One prize among several of a level: its picture, its name and its own sign when the prizes of the level differ.

@export var picture: TextureRect
@export var title: Label
@export var status: PathStatus
@export var name_looks: Array[StringName] = [&"NoirPathPrize", &"NoirPathPrizeLong", &"NoirPathPrizeTiny"]
## Room at the right of the picture for the sign, px.
@export var sign_room: float = 34.0


func setup(prize: Dictionary, own_sign: bool) -> void:
	picture.texture = prize["picture"]
	title.text = prize["words"]
	PathRow.fit(title, name_looks, size.x)
	status.visible = own_sign
	if own_sign:
		picture.offset_right -= sign_room
		picture.offset_left += sign_room * 0.4
	status.show_state(prize["state"])
