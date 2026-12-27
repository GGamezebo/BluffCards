@tool
class_name AppBar
extends PanelContainer

## Top bar of the lobby screens (noir club): title (home), chips balance, club prestige
## (points only for prize places in paid tournaments, concept/economy.md), the player's portrait with the level (account).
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
## Player level in the round token on the portrait.
@export var level_label: Label


var _balance: int = 0


func _ready() -> void:
	prestige_pill.visible = show_prestige
	_apply_emblem()
	if Engine.is_editor_hint():
		return
	logo_button.pressed.connect(func() -> void: ev_home.emit())
	account_button.pressed.connect(func() -> void: ev_account.emit())
	resized.connect(_fit, CONNECT_DEFERRED)  # not while the row is being laid out
	# The screen fills the bar before its first layout: a column of the final width sends no `resized`.
	draw.connect(_fit, CONNECT_DEFERRED | CONNECT_ONE_SHOT)
	_fit()


func set_balance(amount: int) -> void:
	_balance = amount
	balance_label.text = Cards.chips(amount)
	_fit()


func set_prestige(points: int) -> void:
	prestige_label.text = Cards.chips(points)
	_fit()


func set_portrait(portrait_id: int) -> void:
	portrait.portrait_id = portrait_id


func set_level(level: int) -> void:
	level_label.text = str(level)


func _is_fitting() -> bool:
	return get_combined_minimum_size().x <= get_parent_area_size().x


## Long numbers push the title out, then get shorter, never the portrait (home stays in the bottom dock).
func _fit() -> void:
	if not is_inside_tree() or get_parent_area_size().x <= 0.0:
		return
	balance_label.text = Cards.chips(_balance)
	logo_button.visible = true
	logo_button.visible = _is_fitting()
	if not logo_button.visible and not _is_fitting():
		balance_label.text = Cards.chips_short(_balance)


func _apply_emblem() -> void:
	if logo_button != null:
		logo_button.icon = emblem if show_emblem else null
