extends "res://tests/e2e/dev_tools_smoke.gd"

## «Путь игрока» live against a LOCAL server with BC_DEV=1: account → path → a title put on and taken off → «Играть».
##   godot --path . --script res://tests/e2e/player_path_smoke.gd -- --profile=p1 --shots=<dir>
## The same profile again with --again: the title of the first run is still on.
## Set BLUFF_NAKAMA_HOST=127.0.0.1 first: online_local.tres points to the test host.


func _run() -> void:
	_started_ms = Time.get_ticks_msec()
	DisplayServer.window_set_size(Vector2i(390, 844))
	_main = (load("res://main.tscn") as PackedScene).instantiate()
	root.add_child(_main)
	current_scene = _main
	_lobby = await _wait_scene("Lobby")
	await _wait(func() -> bool: return _profile.signed_in, "sign in")
	var again := "--again" in OS.get_cmdline_user_args()
	if not again:
		_lobby.online_events.ev_mark_visited.emit()
		_lobby.online_events.ev_lesson_done.emit()
		await create_timer(1.0).timeout
		_lobby.online_events.ev_dev.emit("level", 10)
		await _wait(func() -> bool: return _profile.owns("throw:cake"), "level 10")
		await create_timer(2.5).timeout
		_shot("rewards")
		_lobby.reward_show.window.later.pressed.emit()
		if _lobby.reward_show.is_open():
			_lobby.reward_show.close()
		await create_timer(1.0).timeout
	if _lobby.name_dialog.visible:
		_lobby.name_dialog.close_button.pressed.emit()
	var path: PathWindow = _lobby.path_window
	_lobby.window_stack.open_stacked_window(_lobby.account_window)
	await create_timer(0.5).timeout
	_shot("account")
	_lobby.account_window.level_button.pressed.emit()
	await create_timer(1.2).timeout
	_shot("path")
	if again:
		_check(_profile.shown_title() == "guest" and path.club_title.visible, "after a restart the title is on")
	else:
		await _tap_title(path, "Применить", "guest")
		await _tap_title(path, "Снять", "")
		await _tap_title(path, "Применить", "guest")
		_check(_lobby.account_window.club_title.value_text == "Званый гость", "the account says the same")
	path.play.pressed.emit()
	await create_timer(1.0).timeout
	_check(_lobby.home_window.visible and not path.visible and _main.get_hfsm().get_mounted_scene("Search") == null, "«Играть»: the tables, no search")
	_shot("play")
	_main.queue_free()
	await create_timer(0.5).timeout
	print("[e2e] OK" if _bad == 0 else "[e2e] FAIL")
	quit(0 if _bad == 0 else 1)


func _tap_title(path: PathWindow, action: String, title: String) -> void:
	for row: PathRow in path.rows.get_children():
		if row.level == 2:
			row.button.pressed.emit()
			break
	await create_timer(0.4).timeout
	_check(path.preview.primary.text == action, action)
	path.preview.primary.pressed.emit()
	await _wait(func() -> bool: return not path.preview.is_open(), "saved")
	_check(_profile.shown_title() == title, "title is «%s»" % title)
	await create_timer(0.4).timeout
