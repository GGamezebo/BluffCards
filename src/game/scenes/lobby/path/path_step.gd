class_name PathStep
extends PathRow

## A level without prizes: a small mark and a thin line. The current one is `path_now.tscn` with «Вы здесь».


## Looks of the number from the largest and the room inside the mark, px.
@export var number_looks: Array[StringName] = [&"NoirPathMarkSmall"]
@export var number_room: float = 49.0


func setup(at: int) -> void:
	level = at
	number.text = str(at)
	fit(number, number_looks, number_room)
