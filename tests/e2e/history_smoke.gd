extends "res://tests/e2e/play_smoke.gd"

## Live run of «Игры» against a local server: leave a game with cards in hand, wait for its end in the
## lobby, restart the app, open the result, go back:
##   godot --path . --script res://tests/e2e/history_smoke.gd -- --profile=history --shots=<dir>


func _boot() -> Node:
	_main = (load("res://main.tscn") as PackedScene).instantiate()
	root.add_child(_main)
	current_scene = _main
	var profile := load("res://src/common/player_profile.tres") as PlayerProfile
	profile.signed_in = false
	profile.unseen_games = 0
	var lobby := await _wait_scene("Lobby")
	await _wait(func() -> bool: return profile.signed_in, "sign in")
	await _frames(20)
	if lobby.name_dialog.visible:
		lobby.name_dialog.close_button.pressed.emit()
		await _frames(2)
	return lobby


func _run() -> void:
	_started_ms = Time.get_ticks_msec()
	DisplayServer.window_set_size(Vector2i(390, 844))
	var profile := load("res://src/common/player_profile.tres") as PlayerProfile
	var view := load("res://src/common/table_view.tres") as TableView
	var lobby := await _boot()
	var before := profile.unseen_games
	lobby.home_window.quick_cards[0].play_button.pressed.emit()
	var table := await _wait_scene("Table", 60.0)
	await _wait(func() -> bool: return view.phase() == "playing" and not table.get("_busy"), "deal")
	(table.get("menu_leave") as Button).pressed.emit()
	(table.get("leave_dialog") as ModalDialog).secondary_button.pressed.emit()
	lobby = await _wait_scene("Lobby")
	await _wait(func() -> bool: return profile.unseen_games == before + 1, "the game ends without me", 300.0)
	if lobby.name_dialog.visible:
		lobby.name_dialog.close_button.pressed.emit()
	var balance := profile.balance
	await _frames(40)
	_shot("home")
	_main.queue_free()
	await create_timer(1.0).timeout
	lobby = await _boot()
	await _wait(func() -> bool: return profile.unseen_games == before + 1 and lobby.unseen_badge.visible, "the badge after a restart")
	var games: GamesWindow = lobby.games_window
	lobby.window_stack.open_stacked_window(games)
	await _wait(func() -> bool: return not games._tiles.is_empty() and games._tiles[0].marked, "the waiting row")
	await _frames(20)
	_shot("list")
	games._tiles[0].pressed.emit()
	var record := await _wait_scene("Record")
	await _wait(func() -> bool: return profile.unseen_games == before, "badge updated locally")
	await create_timer(1.5).timeout
	_shot("record")
	print("[e2e] record moment=", record.moment_block.visible, " place=", record.table_view.result().get("place"))
	record.home_button.pressed.emit()
	await _wait(func() -> bool: return games.is_visible_in_tree() and not games._tiles[0].marked, "back in the list")
	await _frames(20)
	_shot("list-after")
	# The first badge change is optimistic. Check the persisted mark on a fresh client.
	_main.queue_free()
	await create_timer(1.0).timeout
	lobby = await _boot()
	games = lobby.games_window
	lobby.window_stack.open_stacked_window(games)
	await _wait(func() -> bool: return not games._tiles.is_empty() and not games._tiles[0].marked and profile.unseen_games == before, "seen after restart")
	print("[e2e] balance ", balance, " → ", profile.balance)
	_main.queue_free()
	await create_timer(1.0).timeout
	print("[e2e] OK in %.1f s" % ((Time.get_ticks_msec() - _started_ms) / 1000.0))
	quit(0 if balance == profile.balance else 1)
