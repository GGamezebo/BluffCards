class_name LeadersWindow
extends Control

## «Лидерборд»: players by chips, whole table or friends only.

signal ev_scope(scope: String)

@export var tabs: Segmented
@export var list: VBoxContainer
@export var me_line: ListLine
@export var row_scene: PackedScene
@export var empty_label: Label

const SCOPES: Array[String] = ["all", "friends"]


func _ready() -> void:
	tabs.ev_selected.connect(func(index: int) -> void: ev_scope.emit(SCOPES[index]))


func on_window_enter() -> void:
	empty_label.visible = list.get_child_count() == 0
	ev_scope.emit(SCOPES[tabs.selected])


func setup(data: Dictionary, balance: int) -> void:
	for child in list.get_children():
		list.remove_child(child)
		child.queue_free()
	var rows: Array = data.get("rows", [])
	for row in rows:
		var line := row_scene.instantiate() as ListLine
		list.add_child(line)
		var mark := " (вы)" if bool(row.get("me", false)) else ""
		line.setup("%d. %s%s" % [int(row.get("rank", 0)), str(row.get("name", "?")), mark], Cards.chips(int(row.get("score", 0))))
		line.custom_minimum_size.y = 80
		if int(row.get("rank", 0)) in [1, 2, 3]:
			line.caption_label.add_theme_color_override("font_color", Color(0.973, 0.91, 0.69, 1))
	empty_label.visible = rows.is_empty()
	empty_label.text = "Первые места ещё впереди\nСыграйте партию, чтобы попасть в рейтинг."
	var mine: Variant = data.get("me", null)
	var place := "%d место" % int(mine["rank"]) if mine is Dictionary else "—"
	me_line.setup("Вы · %s" % place, "%s фишек" % Cards.chips(balance))
