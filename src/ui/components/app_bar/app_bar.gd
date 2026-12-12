@tool
class_name AppBar
extends PanelContainer

## Top bar of the lobby screens (noir club): title (home), chips balance, club prestige
## (points only for prize places in paid tournaments, concept/economy.md), the player's portrait (account).
## A screen with the settings gear puts its `SettingsButton` first in the row and turns `show_emblem`
## off: the gear takes the card emblem's place.

signal ev_home
signal ev_account

@export var show_prestige: bool = true:
	set(value):
		show_prestige = value
		if prestige_pill != null:
			prestige_pill.visible = value
## Card emblem left of the title; off where the settings gear stands before it.
@export var show_emblem: bool = true:
	set(value):
		show_emblem = value
		_apply_emblem()
@export var emblem: Texture2D
@export var logo_button: Button
@export var balance_label: Label
@export var prestige_pill: Control
@export var prestige_label: Label
@export var account_button: Button
@export var portrait: Portrait


func _ready() -> void:
	prestige_pill.visible = show_prestige
	_apply_emblem()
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



func _apply_emblem() -> void:
	if logo_button != null:
		logo_button.icon = emblem if show_emblem else null
