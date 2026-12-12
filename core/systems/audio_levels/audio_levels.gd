class_name AudioLevels
extends Resource

## Player volume per audio bus (music, sounds…): level, mute and the last level above zero, kept on
## the device and applied to `AudioServer`. One shared `.tres` = one state for every screen: owners
## get it via `@export`, call `ensure_loaded()` before the first sound and listen to `changed`.
## 100% = the bus volume of the bus layout; players' own `volume_db` mix stays untouched.

## Buses the player controls (`default_bus_layout.tres` names).
@export var buses: PackedStringArray = PackedStringArray(["Music", "SFX"])
## Settings file on the device.
@export var save_path: String = "user://audio.cfg"

var _channels: Dictionary[String, AudioChannel] = {}
## Bus volume of the layout, read once before the first change.
var _base_db: Dictionary[String, float] = {}
var _loaded := false


## Loads the saved levels once and applies them; later calls do nothing.
func ensure_loaded() -> void:
	if _loaded:
		return
	_loaded = true
	var config := ConfigFile.new()
	var saved := config.load(save_path) == OK
	for bus in buses:
		var channel := _channel(bus)
		if saved and config.has_section(bus):
			var data := {}
			for key in config.get_section_keys(bus):
				data[key] = config.get_value(bus, key)
			channel.from_dict(data)
	apply()


## Writes the current levels to the device (on a toggle or at the end of a drag, never per frame).
func save() -> Error:
	var config := ConfigFile.new()
	for bus in buses:
		var data := _channel(bus).to_dict()
		for key in data:
			config.set_value(bus, key, data[key])
	return config.save(save_path)


func level(bus: String) -> float:
	return _channel(bus).level


## Silent: muted by the button or at 0%.
func is_silent(bus: String) -> bool:
	return not _channel(bus).is_audible()


func last_level(bus: String) -> float:
	return _channel(bus).last_level


## Sets the slider level (0..1) and applies it; see `AudioChannel.set_level`.
func set_level(bus: String, value: float, commit: bool = true) -> void:
	_channel(bus).set_level(value, commit)
	_apply_bus(bus)
	emit_changed()


## A drag ended on `bus`.
func commit(bus: String) -> void:
	_channel(bus).commit()


## The mute button of `bus`.
func toggle(bus: String) -> void:
	_channel(bus).toggle()
	_apply_bus(bus)
	emit_changed()


## Applies every bus to `AudioServer`.
func apply() -> void:
	for bus in buses:
		_apply_bus(bus)


func _apply_bus(bus: String) -> void:
	var index := AudioServer.get_bus_index(bus)
	if index < 0:
		return
	if not _base_db.has(bus):
		_base_db[bus] = AudioServer.get_bus_volume_db(index)
	var channel := _channel(bus)
	AudioServer.set_bus_mute(index, not channel.is_audible())
	if channel.level > 0.0:
		AudioServer.set_bus_volume_db(index, _base_db[bus] + linear_to_db(channel.level))


func _channel(bus: String) -> AudioChannel:
	if not _channels.has(bus):
		_channels[bus] = AudioChannel.new()
	return _channels[bus]
