class_name BenchSeat
extends Button

## One eliminated player of the bench (`Bench`): a small muted round portrait in a finger-sized button.

@export var portrait: Portrait

var seat: int = -1


func setup(info: Dictionary) -> void:
	seat = int(info.get("seat", -1))
	portrait.portrait_id = int(info.get("avatar", 0))
