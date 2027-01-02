@tool
class_name SettingsDialog
extends ModalDialog

## «Настройки» (sound, language): a compact teal club panel over the dimmed screen with one `VolumeRow` per
## bus — mute button, percent, slider. Changes apply at once and are kept on the device by
## `levels` (saved on a toggle, at the end of a drag and on close); no save button. Not on the
## window stack: Escape / back closes it first. Keyboard / gamepad: up/down picks a row, left/right
## sets the level, accept mutes. Letting go of the sounds slider plays `preview` once.

@export var levels: AudioLevels
@export var rows: Array[VolumeRow] = []
@export var language: LanguageChoice
## One option per language, in the order of `language.codes`.
@export var language_switch: Segmented
## «Заблокированные игроки»: hidden, the lobby shows it and opens the list.
@export var blocked_button: Button
## Short sound played through the sounds bus when its slider is let go above zero.
@export var preview: AudioStreamPlayer

var _dirty := false


func _ready() -> void:
	super._ready()
	if Engine.is_editor_hint():
		return
	if levels == null:
		levels = AudioLevels.new()
	levels.ensure_loaded()
	for row in rows:
		row.ev_toggle.connect(_on_toggle.bind(row))
		row.ev_level.connect(_on_level.bind(row))
		row.ev_released.connect(_on_released.bind(row))
	language_switch.ev_selected.connect(func(index: int) -> void: language.select(language.codes[index]))
	_link_focus()
	_refresh()


## Opens the dialog with the current levels; focus goes to the first slider.
func open_settings() -> void:
	_refresh()
	var entering := not visible
	open_dialog("Настройки")
	if entering and not rows.is_empty() and not OS.has_feature("mobile"):
		rows[0].slider.grab_focus()


func close() -> void:
	if visible and _dirty:
		_save()
	super.close()


## Levels for the owner's log: `{"Music": "40%/off", "SFX": "80%/on"}`.
func levels_summary() -> Dictionary:
	var summary := {}
	for row in rows:
		summary[row.bus] = "%d%%/%s" % [roundi(levels.level(row.bus) * 100.0), "off" if levels.is_silent(row.bus) else "on"]
	return summary


func _apply_tone() -> void:
	super._apply_tone()
	if panel != null:
		panel.theme_type_variation = &"NoirSettingsPanel"


func _on_toggle(row: VolumeRow) -> void:
	levels.toggle(row.bus)
	_save()
	_refresh()


func _on_level(percent: int, dragging: bool, row: VolumeRow) -> void:
	levels.set_level(row.bus, percent / 100.0, not dragging)
	_dirty = true
	_refresh()


func _on_released(row: VolumeRow) -> void:
	levels.commit(row.bus)
	_save()
	if preview != null and String(preview.bus) == row.bus and not levels.is_silent(row.bus):
		preview.play()


func _save() -> void:
	_dirty = false
	levels.save()


func _refresh() -> void:
	for row in rows:
		row.show_state(levels.level(row.bus), levels.is_silent(row.bus))
	language_switch.select(language.codes.find(language.current()))


## Up / down move between the sliders and wrap, so focus never leaves the dialog for the screen below.
func _link_focus() -> void:
	for i in rows.size():
		var slider := rows[i].slider
		var up := rows[posmod(i - 1, rows.size())].slider
		var down := rows[posmod(i + 1, rows.size())].slider
		slider.focus_neighbor_top = slider.get_path_to(up)
		slider.focus_neighbor_bottom = slider.get_path_to(down)
		slider.focus_neighbor_left = NodePath(".")
		slider.focus_neighbor_right = NodePath(".")
