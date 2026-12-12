extends TestCase

## Sound settings: mute keeps the level, 0% comes back to the last level, drags commit at the end,
## the state survives a restart and reaches the Music / SFX buses.

const PATH := "user://test_audio_levels.cfg"


func _fresh() -> AudioLevels:
	DirAccess.remove_absolute(ProjectSettings.globalize_path(PATH))
	var levels := AudioLevels.new()
	levels.save_path = PATH
	return levels


func _restore_buses() -> void:
	for bus in ["Music", "SFX"]:
		var index := AudioServer.get_bus_index(bus)
		AudioServer.set_bus_mute(index, false)
		AudioServer.set_bus_volume_db(index, 0.0)
	DirAccess.remove_absolute(ProjectSettings.globalize_path(PATH))


func test_mute_keeps_level() -> void:
	var channel := AudioChannel.new()
	expect(channel.is_audible() and channel.level == 1.0, "first launch: on at 100%")
	channel.set_level(0.4)
	channel.toggle()
	expect(not channel.is_audible(), "button mutes")
	expect_eq(channel.level, 0.4, "muted channel keeps its level")
	channel.toggle()
	expect(channel.is_audible() and channel.level == 0.4, "second press comes back at 40%")


func test_slider_unmutes() -> void:
	var channel := AudioChannel.new()
	channel.set_level(0.8)
	channel.toggle()
	channel.set_level(0.3, false)
	expect(channel.is_audible(), "moving the grey slider above zero unmutes")
	expect_eq(channel.last_level, 0.8, "a drag in progress does not move the return level")
	channel.commit()
	expect_eq(channel.last_level, 0.3, "the end of the drag does")


func test_zero_returns_to_last_level() -> void:
	var channel := AudioChannel.new()
	channel.set_level(0.6)
	channel.set_level(0.2, false)
	channel.set_level(0.0, false)
	channel.commit()
	expect(not channel.is_audible(), "0% is silent")
	channel.toggle()
	expect(channel.is_audible() and is_equal_approx(channel.level, 0.6), "the button brings back the level before the drag")
	var fresh := AudioChannel.new()
	fresh.from_dict({"level": 0.0, "last_level": 0.0})
	fresh.toggle()
	expect_eq(fresh.level, 1.0, "no history: back to 100%")


func test_saved_state_survives_restart() -> void:
	var levels := _fresh()
	levels.ensure_loaded()
	levels.set_level("Music", 0.4)
	levels.toggle("Music")
	levels.set_level("SFX", 0.8)
	expect_eq(levels.save(), OK, "settings saved")
	var again := AudioLevels.new()
	again.save_path = PATH
	again.ensure_loaded()
	expect(again.is_silent("Music") and is_equal_approx(again.level("Music"), 0.4), "music: off at 40% after restart")
	expect(not again.is_silent("SFX") and is_equal_approx(again.level("SFX"), 0.8), "sounds: on at 80% after restart")
	_restore_buses()


func test_applies_to_buses() -> void:
	var levels := _fresh()
	levels.ensure_loaded()
	var music := AudioServer.get_bus_index("Music")
	var sfx := AudioServer.get_bus_index("SFX")
	expect(not AudioServer.is_bus_mute(music) and is_zero_approx(AudioServer.get_bus_volume_db(music)), "first launch keeps the layout volume")
	levels.set_level("SFX", 0.5)
	expect(is_equal_approx(AudioServer.get_bus_volume_db(sfx), linear_to_db(0.5)), "50% = layout volume −6 dB")
	levels.toggle("Music")
	expect(AudioServer.is_bus_mute(music) and not AudioServer.is_bus_mute(sfx), "only the chosen bus goes quiet")
	levels.set_level("SFX", 0.0)
	expect(AudioServer.is_bus_mute(sfx), "0% mutes the bus")
	_restore_buses()
