@tool
class_name AppBar
extends PanelContainer

## Top bar of the lobby screens (noir club): logo (home), chips balance, club prestige
## (points only for prize places in paid tournaments, concept/economy.md), the player's portrait (account).

signal ev_home
signal ev_account

@export var show_prestige: bool = true:
	set(value):
		show_prestige = value
		if prestige_pill != null:
			prestige_pill.visible = value
@export var logo_button: Button
@export var balance_label: Label
@export var prestige_pill: Control
@export var prestige_label: Label
@export var account_button: Button
@export var portrait: Portrait


func _ready() -> void:
	prestige_pill.visible = show_prestige
	if Engine.is_editor_hint():
		return
	logo_button.pressed.connect(func() -> void: ev_home.emit())
	account_button.pressed.connect(func() -> void: ev_account.emit())


func set_balance(amount: int) -> void:
	balance_label.text = Cards.chips(amount)


func set_prestige(points: int) -> void:
	prestige_label.text = Cards.chips(points)


func set_portrait(portrait_id: int) -> void:
	portrait.portrait_id = portrait_id
