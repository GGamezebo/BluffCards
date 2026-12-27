class_name AccountWindow
extends Control

## «Аккаунт»: current profile, name change, sign-in methods, the lesson again, account deletion (store rule).

signal ev_rename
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
@onready var level_line: ListLine = %Level
@onready var experience: GoalBar = %Experience
@onready var prestige_need: ListLine = %PrestigeNeed
@onready var club_title: ListLine = %ClubTitle


func _ready() -> void:
	resized.connect(_fit_spacing)
	_fit_spacing()
	rename_button.pressed.connect(func() -> void: ev_rename.emit())
	google_button.pressed.connect(func() -> void: ev_link.emit("Google"))
	apple_button.pressed.connect(func() -> void: ev_link.emit("Apple"))
	telegram_button.pressed.connect(func() -> void: ev_link.emit("Telegram"))
	lesson_button.pressed.connect(func() -> void: ev_lesson.emit())
	delete_button.pressed.connect(func() -> void: ev_delete.emit())


func _fit_spacing() -> void:
	var box := rename_button.get_parent() as VBoxContainer
	box.add_theme_constant_override("separation", 9 if size.y < 1100.0 else 14)


func setup(profile: PlayerProfile) -> void:
	var title := profile.club_title()
	club_title.visible = not title.is_empty()
	club_title.setup("Титул", title)
	var need := profile.level_xp_need
	var value := "%d / %d XP" % [profile.level_xp, need] if need > 0 else tr("Максимум")
	level_line.setup(tr("Уровень %d") % profile.level, value)
	experience.visible = need > 0
	if experience.visible:
		experience.setup(need, profile.level_xp)
	prestige_need.visible = need > 0 and profile.level_prestige_need > profile.prestige
	if prestige_need.visible:
		prestige_need.setup("Престиж", "%d / %d" % [profile.prestige, profile.level_prestige_need])
	name_line.setup("Имя", profile.display_name)
	provider_line.setup("Вход", profile.provider_title())
	respect_line.setup("Уважение соперников", str(profile.respect))
