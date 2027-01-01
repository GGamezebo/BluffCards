class_name LanguageChoice
extends Resource

## Language of the interface: the saved choice of the player, or on the very first start the language of
## the device when the game speaks it, else `other`. Kept on the device and applied to
## `TranslationServer`; the texts come from the project's translations (`.po`). One shared `.tres` = one
## state for every screen: owners get it via `@export` and listen to `changed` for texts put together in
## code (plain texts of nodes change by themselves).

const SECTION := "language"
const KEY := "code"

## Languages of the game, two-letter codes.
@export var codes: PackedStringArray = PackedStringArray(["en"])
## Language for a device that speaks none of `codes`.
@export var other: String = "en"
## Settings file on the device.
@export var save_path: String = "user://language.cfg"

var _loaded := false


## Takes the saved language once, or picks and saves one for a new player; later calls do nothing.
func ensure_loaded() -> void:
	if _loaded:
		return
	_loaded = true
	var config := ConfigFile.new()
	var saved := str(config.get_value(SECTION, KEY, "")) if config.load(save_path) == OK else ""
	if saved in codes:
		TranslationServer.set_locale(saved)
		return
	TranslationServer.set_locale(for_device(OS.get_locale_language()))
	save()


## What a device speaking `device` gets on the first start.
func for_device(device: String) -> String:
	return device if device in codes else other


func current() -> String:
	return TranslationServer.get_locale().get_slice("_", 0)


## The player's choice: applied at once and kept.
func select(code: String) -> void:
	if not code in codes or code == current():
		return
	_loaded = true
	TranslationServer.set_locale(code)
	save()
	emit_changed()


func save() -> Error:
	var config := ConfigFile.new()
	config.set_value(SECTION, KEY, current())
	return config.save(save_path)
