@tool
class_name DevDialog
extends ModalDialog

## Dev window: chips, level, experience, prestige, contracts, first games and rewards of the own account by one tap, for
## testing. It only asks (`ev_command`); the server decides whether it obeys (BC_DEV=1). One command at a time.

signal ev_preview_season(index: int)
signal ev_preview_gift(mode: String, day: int)
signal ev_command(op: String, value: int)

@export var state_label: Label
## Every `DevAction` under it is a command.
@export var actions: Control
@export var scroll: ScrollContainer
## The scrolled part is never taller than this share of the screen.
@export_range(0.3, 1.0) var most_height: float = 0.72

var _buttons: Array[DevAction] = []


func _ready() -> void:
	super._ready()
	if Engine.is_editor_hint():
		return
	for i in 6:
		var preview := actions.get_node("Season").get_child(i) as Button
		preview.pressed.connect(ev_preview_season.emit.bind(i))
	for node in actions.find_children("*", "Button", true, false):
		var action := node as DevAction
		if action == null:
			continue
		_buttons.append(action)
		action.pressed.connect(func() -> void:
			if action.op.begins_with("gift_"):
				ev_preview_gift.emit(action.op, action.value)
				return
			_lock(true)
			ev_command.emit(action.op, action.value))
	resized.connect(_fit)


func open_tools(profile: PlayerProfile) -> void:
	_lock(false)
	refresh(profile)
	open_dialog("Dev")
	_fit()


func refresh(profile: PlayerProfile) -> void:
	state_label.text = "Уровень %d · опыт %d / %d\n%s фишек · престиж %s\nПервые бои: %d из 2" % [profile.level, profile.level_xp,
		profile.level_xp_need, Cards.chips(profile.balance), Cards.chips(profile.prestige), profile.completed_games]


## The server answered: the next command may go.
func release() -> void:
	_lock(false)


func _lock(on: bool) -> void:
	for button in _buttons:
		button.disabled = on


func _fit() -> void:
	scroll.custom_minimum_size.y = minf(actions.get_combined_minimum_size().y, size.y * most_height)
