extends TestCase

## Sound settings on screen: the gear centred in each top bar, the size of «…», the dialog
## mutes a channel keeping its level, Escape closes only the dialog, the table stays locked under it.

const PATH := "user://test_settings_dialog.cfg"
const SIZES: Array[Vector2i] = [Vector2i(720, 1558), Vector2i(960, 1280), Vector2i(2048, 1280), Vector2i(2275, 1280)]


func _open(path: String, viewport_size := Vector2i(720, 1280)) -> Node:
	var viewport := SubViewport.new()
	viewport.size = viewport_size
	tree.root.add_child(viewport)
	var scene: Node = load(path).instantiate()
	viewport.add_child(scene)
	scene.initialize(scene._default_data())
	for i in 5:
		await tree.process_frame
	# Never touch the player's real settings file.
	DirAccess.remove_absolute(ProjectSettings.globalize_path(PATH))
	var levels := AudioLevels.new()
	levels.save_path = PATH
	levels.ensure_loaded()
	scene.settings_dialog.levels = levels
	return scene


func _close(scene: Node) -> void:
	scene.deinit()
	scene.get_parent().queue_free()
	for bus in ["Music", "SFX"]:
		AudioServer.set_bus_mute(AudioServer.get_bus_index(bus), false)
		AudioServer.set_bus_volume_db(AudioServer.get_bus_index(bus), 0.0)
	DirAccess.remove_absolute(ProjectSettings.globalize_path(PATH))
	await tree.process_frame


func _escape() -> InputEventAction:
	var escape := InputEventAction.new()
	escape.action = &"ui_cancel"
	escape.pressed = true
	return escape


func test_gear_centred_in_each_bar() -> void:
	for size in SIZES:
		var lobby := await _open("res://src/game/scenes/lobby/lobby.tscn", size)
		var lobby_gear: Rect2 = lobby.settings_button.get_global_rect()
		var bar: Rect2 = lobby.app_bar.get_global_rect()
		var chips: Rect2 = (lobby.app_bar.balance_label.get_parent().get_parent() as Control).get_global_rect()
		expect(absf(lobby_gear.get_center().y - chips.get_center().y) < 1.0, "lobby gear centred with the bar items at %s (%s vs %s)" % [size, lobby_gear, chips])
		expect(bar.encloses(lobby_gear), "lobby gear sits inside the bar at %s" % size)
		var title: Rect2 = lobby.app_bar.logo_button.get_global_rect()
		expect(title.position.x >= lobby_gear.end.x, "lobby title clears the gear at %s" % size)
		expect(lobby.app_bar.logo_button.icon == null, "the gear replaces the card emblem")
		expect(lobby.app_bar.account_button.get_global_rect().end.x <= size.x, "account stays on screen at %s" % size)
		await _close(lobby)
		var table := await _open("res://src/game/scenes/table/table.tscn", size)
		var table_gear: Rect2 = table.settings_button.get_global_rect()
		# The table bar follows the phone mock (gear and «…» of one size there); the lobby keeps its own.
		expect(table_gear.size.x >= 60.0 and lobby_gear.size.x >= 60.0, "both gears stay easy to tap at %s" % size)
		var menu: Rect2 = table.menu_button.get_global_rect()
		expect(table_gear.size.is_equal_approx(menu.size), "gear is the size of «…» at %s" % size)
		expect(absf(table_gear.get_center().y - menu.get_center().y) < 1.0, "gear and «…» share a centre line at %s (%s vs %s)" % [size, table_gear, menu])
		var plate := table.title_label.get_parent().get_parent() as Control
		expect(plate.get_global_rect().position.x >= table_gear.end.x, "title plate starts right of the gear at %s" % size)
		expect(table.menu_button.get_global_rect().position.x > plate.get_global_rect().end.x, "«…» stays right of the title")
		for seat in table.seats_layer.get_children():
			expect(not (seat as Control).get_global_rect().intersects(table_gear), "gear covers no player at %s" % size)
		await _close(table)


func test_mute_keeps_level_and_slider_unmutes() -> void:
	var scene := await _open("res://src/game/scenes/lobby/lobby.tscn")
	var dialog: SettingsDialog = scene.settings_dialog
	scene.settings_button.pressed.emit()
	expect(dialog.visible, "the gear opens the dialog")
	var music: VolumeRow = dialog.rows[0]
	var sounds: VolumeRow = dialog.rows[1]
	music.slider.value = 40
	music.mute_button.pressed.emit()
	sounds.slider.value = 80
	expect(dialog.levels.is_silent("Music") and music.is_silent(), "music off")
	expect_eq(music.percent_label.text, "40%", "muted music keeps 40%")
	expect_eq(music.slider.theme_type_variation, &"NoirSliderMuted", "muted slider is grey")
	expect_eq(music.mute_button.icon, music.icon_off, "struck-through note")
	expect(not dialog.levels.is_silent("SFX") and sounds.percent_label.text == "80%", "sounds on at 80%")
	expect(AudioServer.is_bus_mute(AudioServer.get_bus_index("Music")), "music bus muted")
	music.mute_button.pressed.emit()
	expect(not music.is_silent() and music.percent_label.text == "40%", "music back at 40%")
	expect_eq(music.slider.theme_type_variation, &"NoirSlider", "slider gold again")
	music.mute_button.pressed.emit()
	music.slider.value = 25
	expect(not music.is_silent(), "moving the grey slider unmutes")
	dialog.close()
	var again := AudioLevels.new()
	again.save_path = PATH
	again.ensure_loaded()
	expect(is_equal_approx(again.level("Music"), 0.25) and not again.is_silent("Music"), "closing keeps the change on the device")
	await _close(scene)


func test_escape_closes_only_settings_in_child_window() -> void:
	var scene := await _open("res://src/game/scenes/lobby/lobby.tscn")
	scene.get_node("Column/Frame/Dock").get_child(1).pressed.emit()
	expect(scene.friends_window.visible, "in the friends window")
	scene.settings_dialog.open_settings()
	scene.window_stack._input(_escape())
	expect(scene.friends_window.visible, "escape does not pop the window under the settings")
	scene.settings_dialog._unhandled_input(_escape())
	expect(not scene.settings_dialog.visible and scene.friends_window.visible, "escape closes the settings, the window stays")
	await _close(scene)


func test_table_locked_and_timer_runs_under_settings() -> void:
	var scene := await _open("res://src/game/scenes/table/table.tscn")
	scene.settings_button.pressed.emit()
	expect(scene.settings_dialog.visible, "the table gear opens the dialog")
	expect(scene.settings_dialog.z_index > scene.settings_button.get_parent().z_index, "the dialog covers the gear")
	expect_eq(scene.settings_dialog.mouse_filter, Control.MOUSE_FILTER_STOP, "taps stop at the dialog")
	scene._unhandled_input(_escape())
	expect(not scene.menu_dialog.visible, "table hotkeys do nothing under the settings")
	var left: float = scene.get("_turn_left")
	scene.set("_turn_total", 30.0)
	scene.set("_turn_left", 10.0)
	await tree.process_frame
	await tree.process_frame
	expect(float(scene.get("_turn_left")) < 10.0, "the turn timer keeps running")
	scene.set("_turn_left", left)
	await _close(scene)
