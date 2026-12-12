@tool
class_name VolumeRow
extends HBoxContainer

## One channel of the settings dialog: round mute button (note / speaker, struck through and grey
## while silent), name, percent and a slider that stays live while grey. Shows what it is given and
## only reports the player's moves; `SettingsDialog` owns the state.

## The mute button was pressed.
signal ev_toggle
## The slider moved to `percent` (0..100); `dragging` = the thumb is still held.
signal ev_level(percent: int, dragging: bool)
## The thumb was let go.
signal ev_released

## Bus this row controls (`default_bus_layout.tres` name).
@export var bus: String = "Music"
@export var title: String = "Музыка":
	set(value):
		title = value
		if title_label != null:
			title_label.text = value
@export var icon_on: Texture2D:
	set(value):
		icon_on = value
		_show_icon()
@export var icon_off: Texture2D:
	set(value):
		icon_off = value
		_show_icon()

@export_group("Nodes")
@export var mute_button: Button
@export var title_label: Label
@export var percent_label: Label
@export var slider: HSlider

var _silent := false
var _dragging := false


func _ready() -> void:
	title_label.text = title
	_show_icon()
	if Engine.is_editor_hint():
		return
	mute_button.pressed.connect(func() -> void: ev_toggle.emit())
	slider.drag_started.connect(func() -> void: _dragging = true)
	slider.drag_ended.connect(func(_changed: bool) -> void:
		_dragging = false
		ev_released.emit())
	slider.value_changed.connect(func(value: float) -> void: ev_level.emit(roundi(value), _dragging))
	slider.gui_input.connect(_on_slider_input)


## Shows a level 0..1 and whether the channel is silent (muted or at 0%).
func show_state(level: float, silent: bool) -> void:
	_silent = silent
	var percent := roundi(level * 100.0)
	slider.set_value_no_signal(percent)
	percent_label.text = "%d%%" % percent
	mute_button.set_pressed_no_signal(silent)
	slider.theme_type_variation = &"NoirSliderMuted" if silent else &"NoirSlider"
	_show_icon()


func is_silent() -> bool:
	return _silent


## Keyboard / gamepad: the focused slider's accept presses its mute button.
func _on_slider_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_accept"):
		ev_toggle.emit()
		slider.accept_event()


func _show_icon() -> void:
	if mute_button != null:
		mute_button.icon = icon_off if _silent else icon_on
