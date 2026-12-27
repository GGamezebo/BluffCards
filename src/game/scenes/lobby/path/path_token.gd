class_name PathToken
extends Button

## A prize in the choice of several: its sign with what the player may do with it.

@export var status: PathStatus


func setup(prize: Dictionary) -> void:
	icon = prize["picture"]
	accessibility_name = prize["words"]
	status.show_state(prize["state"])
