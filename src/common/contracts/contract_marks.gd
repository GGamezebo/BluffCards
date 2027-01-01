class_name ContractMarks
extends RefCounted

## What this device has already shown of «Контракты дня», by account: the seal of a day opens once, the
## progress of a finished game plays once (its experience too). Only shows, never money: that is the server's.

const OPENED := "opened"
## The row of the menu has made its entrance.
const MET := "met"
## The menu of the last player here had the plaque.
const MENU := "menu"
const PLAYED := "played"
## The experience of the last finished games (`XpStrip`), asked by `first_of_recent()`.
const EXPERIENCE := "experience"
## Games remembered for one account: an old result may be opened again after newer ones.
const RECENT := 50

var _path: String


func _init(path: String) -> void:
	_path = path


## True only the first time for this value.
func first_time(section: String, account: String, value: String) -> bool:
	if value.is_empty():
		return false
	var config := ConfigFile.new()
	config.load(_path)
	var key := account if not account.is_empty() else "guest"
	if str(config.get_value(section, key, "")) == value:
		return false
	config.set_value(section, key, value)
	config.save(_path)
	return true


## Whether the last player here was past the lesson: the menu takes its shape before the server answers.
func menu_open() -> bool:
	var config := ConfigFile.new()
	config.load(_path)
	return bool(config.get_value(MENU, "open", false))


func remember_menu(open: bool) -> void:
	var config := ConfigFile.new()
	config.load(_path)
	if bool(config.get_value(MENU, "open", false)) != open:
		config.set_value(MENU, "open", open)
		config.save(_path)


## True only the first time for this value among the last `RECENT` ones, whatever came between.
func first_of_recent(section: String, account: String, value: String) -> bool:
	if value.is_empty():
		return false
	var config := ConfigFile.new()
	config.load(_path)
	var key := account if not account.is_empty() else "guest"
	var saved: Variant = config.get_value(section, key, "") # `null` = no default for Godot: an error in the log
	var known: PackedStringArray = []
	if saved is PackedStringArray:
		known = saved
	elif saved is String and not saved.is_empty():
		known.append(saved) # an older build kept only the last game
	if value in known:
		return false
	known.append(value)
	config.set_value(section, key, known.slice(maxi(0, known.size() - RECENT)))
	config.save(_path)
	return true
