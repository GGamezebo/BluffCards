@tool
extends EditorPlugin

const TOOLBAR := preload("res://addons/ui_preview/toolbar.tscn")
const WIDTH := "display/window/size/window_width_override"
const HEIGHT := "display/window/size/window_height_override"
const SIZES: Array[Vector2i] = [Vector2i(390, 844), Vector2i(1280, 800)]

var _toolbar: HBoxContainer
var _preset: OptionButton


func _enter_tree() -> void:
	_toolbar = TOOLBAR.instantiate() as HBoxContainer
	_preset = _toolbar.get_node("Preset") as OptionButton
	_sync_selection()
	_preset.item_selected.connect(_select_preset)
	add_control_to_container(CONTAINER_TOOLBAR, _toolbar)


func _exit_tree() -> void:
	if is_instance_valid(_toolbar):
		remove_control_from_container(CONTAINER_TOOLBAR, _toolbar)
		_toolbar.queue_free()
	_toolbar = null
	_preset = null


func _sync_selection() -> void:
	var current := Vector2i(int(ProjectSettings.get_setting(WIDTH, 0)), int(ProjectSettings.get_setting(HEIGHT, 0)))
	var index := SIZES.find(current)
	_preset.select(index if index >= 0 else 2)


func _select_preset(index: int) -> void:
	if index < 0 or index >= SIZES.size():
		return
	var old_width: Variant = ProjectSettings.get_setting(WIDTH)
	var old_height: Variant = ProjectSettings.get_setting(HEIGHT)
	ProjectSettings.set_setting(WIDTH, SIZES[index].x)
	ProjectSettings.set_setting(HEIGHT, SIZES[index].y)
	var error := ProjectSettings.save()
	if error != OK:
		ProjectSettings.set_setting(WIDTH, old_width)
		ProjectSettings.set_setting(HEIGHT, old_height)
		_sync_selection()
		push_error("UI Preview: не удалось сохранить размер окна: %s" % error_string(error))
		return
	print("UI Preview: %s. Следующий запуск F5 / F6 использует этот размер." % _preset.get_item_text(index))
