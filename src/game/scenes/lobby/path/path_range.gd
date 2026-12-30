class_name PathRange
extends PathRow

## A run of empty levels in one row; a tap anywhere on it opens and closes the run.

@export var chevron: Control


func setup(from: int, to: int, open: bool) -> void:
	level = from
	number.text = "%d–%d" % [from, to]
	chevron.rotation = PI if open else 0.0
	button.accessibility_name = tr("Уровни %d–%d") % [from, to]
