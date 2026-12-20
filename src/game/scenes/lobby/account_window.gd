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
	name_line.setup("Имя", profile.display_name)
	provider_line.setup("Вход", profile.provider_title())
	respect_line.setup("Уважение соперников", str(profile.respect))
