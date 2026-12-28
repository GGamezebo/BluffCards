class_name AccountWindow
extends Control

## «Мой профиль» (`plans/progress/refs/my-profile.png`): own header with the balances (the lobby hides its
## bar meanwhile), the portrait art (`ProfileArt`, parallax) with the name ✎, the title ⌄ and the respect over
## its right side, the card of «Путь игрока», then «Аккаунт»: sign-in, providers, the lesson again, deletion
## (store rule). The art keeps its 852:690 shape while it fits; a low screen shortens it so the actions stay.

signal ev_rename
## The title line: choose what the others see.
signal ev_title
## The card of the level: the way through the levels and their prizes.
signal ev_path
signal ev_link(provider: String)
signal ev_lesson
signal ev_delete

## Height of the art per unit of width (the approved picture: 852 × 690).
@export var art_ratio: float = 690.0 / 852.0
## The art never gets lower than this on a short screen, px.
@export var min_art_height: float = 300.0
## A name longer than this many letters takes the smaller look.
@export var long_name: int = 7
@export_group("Nodes")
@export var scroll: ScrollContainer
@export var box: VBoxContainer
@export var stage: Control
@export var art: ProfileArt
@export var back_button: Button
@export var balance_label: Label
@export var prestige_label: Label
@export var name_label: Label
@export var rename_button: Button
@export var title_button: Button
@export var title_label: Label
@export var title_chevron: Control
@export var respect_label: Label
@export var level_button: Button
@export var level_number: Label
@export var xp_label: Label
@export var experience: XpBar
@export var prestige_need: Label
@export var provider_label: Label
@export var link_label: Label
@export var google_button: Button
@export var apple_button: Button
@export var telegram_button: Button
@export var lesson_button: Button
@export var delete_button: Button


func _ready() -> void:
	resized.connect(_inset)
	_inset()
	scroll.resized.connect(_fit)
	box.minimum_size_changed.connect(_fit)
	_fit()
	level_button.pressed.connect(func() -> void: ev_path.emit())
	title_button.pressed.connect(func() -> void: ev_title.emit())
	rename_button.pressed.connect(func() -> void: ev_rename.emit())
	google_button.pressed.connect(func() -> void: ev_link.emit("Google"))
	apple_button.pressed.connect(func() -> void: ev_link.emit("Apple"))
	telegram_button.pressed.connect(func() -> void: ev_link.emit("Telegram"))
	lesson_button.pressed.connect(func() -> void: ev_lesson.emit())
	delete_button.pressed.connect(func() -> void: ev_delete.emit())


func _inset() -> void:
	var actions := delete_button.get_parent() as VBoxContainer
	actions.add_theme_constant_override("separation", 28 if size.y >= 1380.0 else 10)
	var margin := maxf(0.0, (size.x - 760.0) * 0.5)
	scroll.offset_left = margin
	scroll.offset_right = -margin


## The art as tall as its shape asks, less when the rest would not fit on the screen.
func _fit() -> void:
	var width := scroll.size.x
	if width <= 0.0:
		return
	var full := roundf(width * art_ratio)
	var rest := box.get_combined_minimum_size().y - stage.custom_minimum_size.y
	stage.custom_minimum_size.y = clampf(scroll.size.y - rest, minf(min_art_height, full), full)


func setup(profile: PlayerProfile) -> void:
	art.setup(profile.avatar)
	balance_label.text = Cards.chips(profile.balance)
	prestige_label.text = Cards.chips(profile.prestige)
	%Title.text = tr("Профиль") if balance_label.text.length() + prestige_label.text.length() > 7 else tr("Мой профиль")
	name_label.text = profile.display_name
	name_label.tooltip_text = profile.display_name
	name_label.custom_minimum_size.y = 96.0 if profile.display_name.length() > long_name else 0.0
	name_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART if profile.display_name.length() > long_name else TextServer.AUTOWRAP_OFF
	name_label.theme_type_variation = &"NoirProfileNameLong" if profile.display_name.length() > long_name else &"NoirProfileName"
	var title := profile.club_title()
	title_button.visible = not profile.owned_titles().is_empty()
	title_button.disabled = not profile.title_choice
	title_chevron.visible = profile.title_choice
	title_label.text = title if not title.is_empty() else tr("Без титула")
	respect_label.text = Cards.chips(profile.respect)
	var need := profile.level_xp_need
	level_number.text = str(profile.level)
	level_number.theme_type_variation = &"NoirProfileLevelLong" if profile.level >= 100 else &"NoirProfileLevel"
	level_button.accessibility_name = tr("Путь игрока, уровень %d") % profile.level
	xp_label.text = "%s / %s XP" % [Cards.chips(profile.level_xp), Cards.chips(need)] if need > 0 else tr("Максимум")
	experience.setup(profile.level_xp, need)
	prestige_need.visible = need > 0 and profile.level_prestige_need > profile.prestige
	xp_label.theme_type_variation = &"NoirCaption" if prestige_need.visible else &"NoirCardWord"
	if prestige_need.visible:
		prestige_need.text = tr("Престиж %d / %d") % [profile.prestige, profile.level_prestige_need]
	provider_label.text = profile.provider_title()
	link_label.visible = profile.provider == "guest"
	_fit()
