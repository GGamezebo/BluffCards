class_name BlockedRow
extends HBoxContainer

## One player of «Заблокированные игроки»: face, name and the button that lets them back.

signal ev_unblock(user_id: String)

@export var portrait: Portrait
@export var name_label: Label
@export var button: Button

var user_id: String = ""


func _ready() -> void:
	button.pressed.connect(func() -> void: ev_unblock.emit(user_id))


func setup(player: Dictionary) -> void:
	user_id = str(player.get("id", ""))
	portrait.portrait_id = int(player.get("avatar", 0))
	name_label.text = str(player.get("name", ""))
	button.accessibility_name = "%s: %s" % [tr("Разблокировать"), tr(name_label.text)]
