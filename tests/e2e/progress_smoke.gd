extends "res://tests/e2e/reactions_smoke.gd"

## Local Nakama only. Use a fresh --profile=qa... and --shots=build/<profile>.
## First run plays a public game. --archive --game=<id> checks it after a restart.
## --inspect checks the profile. --role=holder and --role=guest meet at the next table.
## Use separate shot folders and start the two roles together on a quiet local server.
func _run() -> void:
	_started_ms = Time.get_ticks_msec()
	var config := OnlineConfig.new()
	config.load_overrides()
	if config.address() != "127.0.0.1:7360" or not config.profile.begins_with("qa"):
		quit(1)
		return
	node_added.connect(func(node: Node) -> void:
		if "seen_path" in node:
			node.seen_path = "user://seen_%s.cfg" % config.profile
	)
	DisplayServer.window_set_size(Vector2i(390, 844))
	_main = (load("res://main.tscn") as PackedScene).instantiate()
	root.add_child(_main)
	current_scene = _main
	_lobby = await _wait_scene("Lobby")
	await _wait(func() -> bool: return _profile.signed_in, "sign in")
	if not _profile.dev_tools:
		quit(1)
		return
	var online: OnlineEvents = _lobby.online_events
	online.ev_mark_visited.emit()
	online.ev_lesson_done.emit()
	await create_timer(1.0).timeout
	if _lobby.name_dialog.visible:
		_lobby.name_dialog.close_button.pressed.emit()
	if _arg("role") in ["holder", "guest"]:
		await _next_table(_arg("role") == "holder")
	elif "--inspect" in OS.get_cmdline_user_args():
		await _inspect()
	elif "--archive" in OS.get_cmdline_user_args():
		await _archive()
	else:
		await _earn(online)
	_main.queue_free()
	await create_timer(0.6).timeout
	print("[e2e] OK" if _bad == 0 else "[e2e] FAIL")
	quit(0 if _bad == 0 else 1)


func _snapshot(label: String) -> void:
	var state := {"level": _profile.level, "xp": _profile.level_xp, "need": _profile.level_xp_need,
		"balance": _profile.balance, "prestige": _profile.prestige, "title": _profile.shown_title(),
		"items": _profile.level_items, "pending": _profile.new_rewards}
	print("[progress] ", label, " ", JSON.stringify(state))
	var file := FileAccess.open(_shots_dir.path_join(label + ".json"), FileAccess.WRITE)
	file.store_string(JSON.stringify(state, "  "))


func _earn(online: OnlineEvents) -> void:
	if _profile.level != 1 or not _profile.level_items.is_empty():
		_bad += 1
		return
	online.ev_dev.emit("level", 9)
	await _wait(func() -> bool: return _profile.level == 9, "level 9")
	await create_timer(2.0).timeout
	if _lobby.reward_show.is_open():
		_lobby.reward_show.close()
	online.ev_rewards_seen.emit(_profile.new_rewards.duplicate())
	await create_timer(1.0).timeout
	online.ev_set_title.emit("regular")
	await _wait(func() -> bool: return _profile.shown_title() == "regular", "regular")
	online.ev_dev.emit("level_edge", 0)
	await _wait(func() -> bool: return _profile.level_xp == 299, "edge")
	_snapshot("before")
	_check(_profile.new_rewards.is_empty() and not _profile.owns("throw:cake") and not _profile.owns("title:sharper"), "clean edge")
	_lobby.home_window.quick_cards[0].play_button.pressed.emit()
	var table := await _wait_scene("Table", 90.0)
	await _wait(func() -> bool: return _view.phase() == "playing", "deal")
	await _play_until_done(table, _view)
	var result := await _wait_scene("Result", 60.0)
	await _wait(func() -> bool: return result.reward_show.is_open(), "level up")
	await create_timer(2.5).timeout
	var window: LevelUp = result.reward_show.window
	var progress: Dictionary = _view.result()["progress"]
	print("[progress] game=", _view.data.get("game"), " ", JSON.stringify(progress))
	_check_transition(progress)
	_snapshot("earned")
	_check(_profile.level == 10 and _profile.level_xp == int(progress.xp) - 1, "carry")
	_check(window._rewards.size() == 2 and _profile.owns("throw:cake") and _profile.owns("title:sharper"), "both rewards")
	var coins := _profile.balance
	for key in ["throw:cake", "title:sharper"]:
		var index := window._rewards.find_custom(func(row: Dictionary) -> bool: return row.key == key)
		if index < 0:
			_check(false, "missing preview " + key)
			return
		window._preview(index)
		if key == "throw:cake":
			await create_timer(0.4).timeout
			_shot("cake")
	await create_timer(0.6).timeout
	_shot("title")
	window.primary.pressed.emit()
	await _wait(func() -> bool: return _profile.shown_title() == "sharper" and not window.is_open(), "apply")
	await create_timer(1.5).timeout
	_check(_profile.balance == coins and _profile.new_rewards.is_empty(), "no charge or pending")
	_snapshot("after")
	_shot("result")
	result.home_button.pressed.emit()
	_lobby = await _wait_scene("Lobby")
	await create_timer(0.8).timeout
	await _inspect()


func _inspect() -> void:
	if _lobby.name_dialog.visible:
		_lobby.name_dialog.close_button.pressed.emit()
		await _frames(10)
	_lobby.window_stack.open_stacked_window(_lobby.account_window)
	await create_timer(0.6).timeout
	var account: AccountWindow = _lobby.account_window
	_check(account.title_label.text == "Шулер" and not _lobby.app_bar.visible, "profile title and header")
	_shot("profile")
	account.ev_settings.emit()
	_lobby.settings_dialog.secondary_button.pressed.emit()
	_lobby.get_node("%AccountDialog").secondary_button.pressed.emit()
	_check(_lobby.delete_dialog.visible, "confirmation before deletion")
	_lobby.delete_dialog.secondary_button.pressed.emit()
	_check(not _lobby.delete_dialog.visible and account.visible, "deletion cancelled")
	_lobby.account_window.level_button.pressed.emit()
	await create_timer(0.9).timeout
	_shot("path")
	var path: PathWindow = _lobby.path_window
	var position := path.scroll.scroll_vertical
	for row: PathRow in path.rows.get_children():
		if row.level == 10:
			row.button.pressed.emit()
			break
	await create_timer(0.5).timeout
	_check(path.preview.is_open(), "level preview")
	_shot("choice")
	path.preview.close()
	await _frames(10)
	_check(position == path.scroll.scroll_vertical, "position kept")
	path.play.pressed.emit()
	await create_timer(0.8).timeout
	_check(_lobby.home_window.visible and _main.get_hfsm().get_mounted_scene("Search") == null, "no auto search")


func _check_transition(progress: Dictionary) -> void:
	var before: Dictionary = progress.get("before", {})
	var after: Dictionary = progress.get("after", {})
	_check(before.get("level") == 9 and before.get("xp") == 299 and before.get("xpNeed") == 300, "start at 9")
	_check(after.get("level") == 10 and after.get("xp") == int(progress.get("xp", 0)) - 1, "end at 10")


func _archive() -> void:
	_snapshot("restart")
	_check(_profile.owns("throw:cake") and _profile.shown_title() == "sharper" and _profile.new_rewards.is_empty(), "persisted")
	var games: GamesWindow = _lobby.games_window
	_lobby.window_stack.open_stacked_window(games)
	await _wait(func() -> bool: return not games._tiles.is_empty(), "history")
	var index := 0
	if not _arg("game").is_empty():
		index = games._records.find_custom(func(record: GameRecord) -> bool: return record.data.get("id") == _arg("game"))
		if index < 0:
			_bad += 1
			return
	games._tiles[index].pressed.emit()
	var record := await _wait_scene("Record")
	await create_timer(1.5).timeout
	_shot("archive")
	print("[progress] archive=", record.table_view.data.get("game"), " ", JSON.stringify(record.table_view.result().get("progress")))
	_check_transition(record.table_view.result().get("progress", {}))
	_check(_arg("game").is_empty() or record.table_view.data.get("game") == _arg("game"), "same game")
	_check(not record.reward_show.is_open(), "no repeated window")


## Pair --role=holder with --role=guest on another clean local profile.
func _next_table(holder: bool) -> void:
	if holder:
		_check(_profile.owns("throw:cake") and _profile.shown_title() == "sharper", "earned rights")
	else:
		_check(_profile.level_items.is_empty(), "guest without prizes")
		await create_timer(2.5).timeout
	_lobby.home_window.quick_cards[0].play_button.pressed.emit()
	await _sit(await _wait_scene("Table", 90.0))
	await _wait(func() -> bool: return _view.phase() == "playing" and not _table.get("_busy"), "deal")
	if holder:
		await create_timer(5.0).timeout
		await _throw_cake()
		_check(_mine("throw", 5) == 1, "earned throw")
	else:
		var rival := -1
		for seat: int in _table.get("_seat_nodes"):
			if _view.seat(seat).get("title") == "sharper" and int(_view.seat(seat).get("level", 0)) == 10:
				rival = seat
		_check(rival >= 0, "sharper at the next table")
		if rival < 0:
			return
		var public := _view.seat(rival)
		print("[progress] public fields ", public.keys())
		for key in ["balance", "xp", "level_xp", "new_rewards", "level_items", "level_grants", "progress"]:
			_check(not public.has(key), "private " + key)
		_table._open_player(rival)
		await create_timer(0.7).timeout
		_shot("sharper")
		_check(_table.club_card.honor_label.text == "Шулер", "title in card")
		_table.club_card.friend_button.pressed.emit()
		await create_timer(0.8).timeout
		_check(_table.club_card.relation in [ClubCard.SENT, ClubCard.FRIEND], "friend action")
		_table.club_card.close()
		_table.match_events.ev_intent.emit(MatchOps.REACT, {"kind": "throw", "id": 5, "target": rival})
		await _wait(func() -> bool: return _hits == 1, "cake hit", 20.0)
		_check("reaction_locked" in _errors, "guest refused")
		_shot("hit")
	_table.menu_leave.pressed.emit()
	if _table.leave_dialog.visible:
		_table.leave_dialog.secondary_button.pressed.emit()
	await _wait_scene("Lobby")
