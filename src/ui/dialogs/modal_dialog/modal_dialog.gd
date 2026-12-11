@tool
class_name ModalDialog
extends Control

## Centered modal over a screen (confirmations, rank info, «Миссия пройдена»). Not on the window
## stack. Extra controls of a concrete dialog go into `content` in the owner's scene.

signal ev_primary
signal ev_secondary
## The dialog appeared (not emitted when an open dialog only changes its text).
signal ev_opened
signal ev_closed

@export var title_label: Label
@export var body_label: Label
@export var content: Container
@export var primary_button: Button
@export var secondary_button: Button
@export var close_button: Button
@export var panel: PanelContainer
## Risky choice (leave the table, delete the account): claret panel and the named button turns red;
## the other one stays the safe way out.
@export_enum("None", "Primary", "Secondary") var risky_button: int = 0:
	set(value):
		risky_button = value
		_apply_tone()
## Tap on the dim background closes the dialog.
@export var dismissable: bool = true
var _arrival: Tween
var _previous_focus: WeakRef


func _ready() -> void:
	_apply_tone()
	if Engine.is_editor_hint():
		return
	primary_button.pressed.connect(func() -> void: ev_primary.emit())
	secondary_button.pressed.connect(func() -> void: ev_secondary.emit())
	close_button.pressed.connect(close)


func open_dialog(title: String, body: String = "", primary: String = "", secondary: String = "") -> void:
	# Socket shutdown can reach a detached scene before its registry releases it.
	if not is_inside_tree() or is_queued_for_deletion():
		return
	var viewport := get_viewport()
	if viewport == null:
		return
	var entering := not visible
	if entering:
		_previous_focus = weakref(viewport.gui_get_focus_owner())
	title_label.text = title
	body_label.text = body
	body_label.visible = not body.is_empty()
	primary_button.text = primary
	primary_button.visible = not primary.is_empty()
	secondary_button.text = secondary
	secondary_button.visible = not secondary.is_empty()
	close_button.visible = dismissable
	show()
	if entering:
		if _arrival != null:
			_arrival.kill()
		modulate.a = 0.0
		_arrival = create_tween()
		_arrival.tween_property(self, "modulate:a", 1.0, 0.2).set_trans(Tween.TRANS_SINE)
		ev_opened.emit()
	if primary_button.visible and entering:
		primary_button.grab_focus()
	elif entering and dismissable:
		close_button.grab_focus()


func close() -> void:
	if not visible:
		return
	hide()
	if _previous_focus != null:
		var previous := _previous_focus.get_ref() as Control
		if previous != null and previous.is_visible_in_tree():
			previous.grab_focus()
	ev_closed.emit()


func _gui_input(event: InputEvent) -> void:
	if dismissable and event is InputEventMouseButton and event.pressed:
		close()
		accept_event()

func _input(event: InputEvent) -> void:
	if not visible or not (event.is_action_pressed("ui_focus_next") or event.is_action_pressed("ui_focus_prev")):
		return
	var controls: Array[Control] = []
	for node in find_children("*", "Control", true, false):
		var control := node as Control
		if control.is_visible_in_tree() and control.focus_mode != Control.FOCUS_NONE:
			if control is BaseButton and control.disabled:
				continue
			controls.append(control)
	if not controls.is_empty():
		var current := controls.find(get_viewport().gui_get_focus_owner())
		var direction := -1 if event.is_action_pressed("ui_focus_prev") else 1
		controls[posmod(current + direction, controls.size())].grab_focus()
	get_viewport().set_input_as_handled()


func _unhandled_input(event: InputEvent) -> void:
	if visible and dismissable and event.is_action_pressed("ui_cancel"):
		close()
		get_viewport().set_input_as_handled()


func _apply_tone() -> void:
	if panel == null or primary_button == null or secondary_button == null:
		return
	panel.theme_type_variation = &"NoirPanel" if risky_button == 0 else &"NoirPanelRed"
	primary_button.theme_type_variation = &"NoirDangerButton" if risky_button == 1 else &"NoirGoldButton"
	secondary_button.theme_type_variation = &"NoirDangerButton" if risky_button == 2 else &"NoirLineButton"
