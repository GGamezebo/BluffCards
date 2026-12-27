class_name AccountWindow
extends Control

## «Аккаунт»: current profile, name change, sign-in methods, the lesson again, account deletion (store rule).

signal ev_rename
## The title line: choose what the others see.
signal ev_title
## The line of the level: the way through the levels and their prizes.
signal ev_path
signal ev_link(provider: String)
signal ev_lesson
signal ev_delete

@export var name_line: ListLine
@export var rename_button: Button
@export var provider_line: ListLine
@export var respect_line: ListLine
@export var google_button: Button
@export var apple_button: Button
@export var telegram_button: Button
@export var lesson_button: Button
@export var delete_button: Button
@onready var level_button: Button = %LevelButton
@onready var level_line: ListLine = %Level
@onready var experience: XpBar = %Experience
@onready var prestige_need: ListLine = %PrestigeNeed
@onready var club_title: ListLine = %ClubTitle
@onready var title_button: Button = %TitleButton


func _ready() -> void:
	resized.connect(_fit_spacing)
	_fit_spacing()
	level_button.pressed.connect(func() -> void: ev_path.emit())
	title_button.pressed.connect(func() -> void: ev_title.emit())
	rename_button.pressed.connect(func() -> void: ev_rename.emit())
	google_button.pressed.connect(func() -> void: ev_link.emit("Google"))
	apple_button.pressed.connect(func() -> void: ev_link.emit("Apple"))
	telegram_button.pressed.connect(func() -> void: ev_link.emit("Telegram"))
	lesson_button.pressed.connect(func() -> void: ev_lesson.emit())
	delete_button.pressed.connect(func() -> void: ev_delete.emit())


func _fit_spacing() -> void:
	var box := rename_button.get_parent() as VBoxContainer
	var compact := size.y < 1200.0
	box.add_theme_constant_override("separation", 6 if compact else 14)
	var providers := google_button.get_parent() as BoxContainer
	providers.vertical = not compact
	for button: Button in [google_button, apple_button, telegram_button]:
		button.alignment = HORIZONTAL_ALIGNMENT_CENTER if compact else HORIZONTAL_ALIGNMENT_LEFT


func setup(profile: PlayerProfile) -> void:
	var title := profile.club_title()
	title_button.visible = not profile.owned_titles().is_empty()
	title_button.disabled = not profile.title_choice
	club_title.setup("Титул", title if not title.is_empty() else "Без титула")
	var need := profile.level_xp_need
	var value := "%s / %s XP" % [Cards.chips(profile.level_xp), Cards.chips(need)] if need > 0 else tr("Максимум")
	level_button.accessibility_name = tr("Путь игрока, уровень %d") % profile.level
	level_line.setup(tr("Уровень %d") % profile.level, value)
	experience.setup(profile.level_xp, need)
	prestige_need.visible = need > 0 and profile.level_prestige_need > profile.prestige
	if prestige_need.visible:
		prestige_need.setup("Престиж", "%d / %d" % [profile.prestige, profile.level_prestige_need])
	name_line.setup("Имя", profile.display_name)
	provider_line.setup("Вход", profile.provider_title())
	respect_line.setup("Уважение соперников", str(profile.respect))
