class_name ReactionRow
extends VBoxContainer

## One section of the reactions catalog: a gold title centred between two fading gold lines over a
## grid of buttons. The sheet fills it with `add` and reads the buttons back.

@export_group("Nodes")
@export var header: Control
@export var title_label: Label
@export var grid: GridContainer
@export_group("Look")
@export var title: String = ""
@export_range(1, 6) var columns: int = 4


func _ready() -> void:
	setup(title, columns)


func setup(new_title: String, new_columns: int) -> void:
	title = new_title
	columns = new_columns
	title_label.text = new_title
	header.visible = not new_title.is_empty()
	grid.columns = new_columns


func clear() -> void:
	for child in grid.get_children():
		grid.remove_child(child)
		child.queue_free()


func add(button: Button) -> void:
	grid.add_child(button)


func buttons() -> Array[Button]:
	var out: Array[Button] = []
	for child in grid.get_children():
		if child is Button:
			out.append(child)
	return out
