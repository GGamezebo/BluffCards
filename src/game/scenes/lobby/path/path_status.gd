class_name PathStatus
extends TextureRect

## The sign of what the player may do with a prize: a tick (worn or works by itself), a chevron (may be put on), a
## padlock (later). Nothing while the server has not given it yet.

@export var signs: Dictionary[int, Texture2D] = {}


func show_state(state: PlayerPath.State) -> void:
	texture = signs.get(state)
