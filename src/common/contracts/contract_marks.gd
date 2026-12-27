class_name ContractMarks
extends RefCounted

## What this device has already shown of «Контракты дня», by account: the seal of a day opens once, the
## progress of a finished game plays once. Only shows, never money: that is the server's.

const OPENED := "opened"
## The row of the menu has made its entrance.
const MET := "met"
const PLAYED := "played"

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
