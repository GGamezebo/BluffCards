class_name TableHint
extends PanelContainer

## First-time hint card over the opponents' row: one short explanation and «Понятно».
## The table decides what to say and when; this only shows, hides and reports the tap.

signal ev_dismissed(id: String)

@export var text_label: Label
@export var ok_button: Button
## Fade in / out, seconds.
@export var fade_sec: float = 0.2

var hint_id: String = ""
var _tween: Tween


func _ready() -> void:
	ok_button.pressed.connect(func() -> void:
		var id := hint_id
		hide_hint()
		ev_dismissed.emit(id))


func show_hint(id: String, text: String) -> void:
	if id == hint_id and visible:
		text_label.text = text
		return
	hint_id = id
	text_label.text = text
	_fade(1.0)


func hide_hint() -> void:
	if hint_id.is_empty() and not visible:
		return
	hint_id = ""
	_fade(0.0)


func _fade(alpha: float) -> void:
	if _tween != null:
		_tween.kill()
	if alpha > 0.0:
		if not visible:
			modulate.a = 0.0
		show()
	if not is_inside_tree():
		modulate.a = alpha
		visible = alpha > 0.0
		return
	_tween = create_tween()
	_tween.tween_property(self, "modulate:a", alpha, fade_sec)
	if alpha <= 0.0:
		_tween.tween_callback(hide)
