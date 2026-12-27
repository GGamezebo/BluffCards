extends "res://tests/e2e/awards_smoke.gd"

## Live «Контракты дня» against a LOCAL server. Without --chest: plays a public quick game (as awards_smoke),
## then compares the steps of the result, the contracts of the day, the wallet and the record.
## With --chest: the account's chest must be ready; opens it with several taps at once, compares the wallet,
## then asks once more past the client. Two copies with different --profile meet at one table.

var _contracts: DailyContracts = load("res://src/common/contracts/daily_contracts.tres")
var _profile: PlayerProfile = load("res://src/common/player_profile.tres")
var _bad: PackedStringArray = []


func _run() -> void:
	_started_ms = Time.get_ticks_msec()
	DisplayServer.window_set_size(Vector2i(390, 844))
	_main = (load("res://main.tscn") as PackedScene).instantiate()
	root.add_child(_main)
	current_scene = _main
	var lobby := await _wait_scene("Lobby")
	await _wait(func() -> bool: return _profile.signed_in and _contracts.is_ready(), "sign in and the contracts")
	lobby.online_events.ev_mark_visited.emit()
	if not _profile.lesson_done:
		_check(not lobby.home_window.contracts_row.visible, "no row before the lesson")
		lobby.online_events.ev_lesson_done.emit()
		_profile.emit_changed()
	await _frames(40)
	if lobby.name_dialog.visible:
		lobby.name_dialog.close_button.pressed.emit()
	await _frames(40)
	_check(lobby.home_window.contracts_row.visible, "the row after the lesson")
	_shot("lobby")
	print("[contracts] user=", _profile.user_id, " day=", _contracts.day, " goals=", JSON.stringify(_contracts.goals), " chest=", _contracts.chest, " balance=", _profile.balance)
	if "--chest" in OS.get_cmdline_user_args():
		await _open_chest(lobby)
	else:
		await _play_game(lobby)
	for problem in _bad:
		print("[contracts] BAD ", problem)
	_main.queue_free()
	await create_timer(1.0).timeout
	print("[e2e] OK" if _bad.is_empty() else "[e2e] FAIL")
	quit(0 if _bad.is_empty() else 1)


func _check(good: bool, what: String) -> void:
	if not good:
		_bad.append(what)


func _play_game(lobby: Node) -> void:
	var view := load("res://src/common/table_view.tres") as TableView
	var before := _profile.balance
	var day := _contracts.day
	var had := {}
	for goal in _contracts.goals:
		had[goal["id"]] = goal["have"]
	lobby.home_window.quick_cards[0].play_button.pressed.emit()
	var table := await _wait_scene("Table", 90.0)
	table.match_events.ev_view.connect(func(data: Dictionary, _e: Array) -> void:
		if data.get("result") is Dictionary and data["result"].has("contracts") and data.get("phase") != "finished":
			_check(false, "contracts before the end"))
	await _wait(func() -> bool: return view.phase() == "playing" and not table.get("_busy"), "the deal")
	await _play(table, view)
	var result := await _wait_scene("Result", 90.0)
	await create_timer(0.95).timeout
	_shot("result-playing")
	await create_timer(1.6).timeout
	_shot("result")
	var res := view.result()
	var steps := DailyContracts.goals_of(res.get("contracts", {}).get("steps"))
	print("[contracts] result game=", view.data.get("game"), " me=", view.me(), " steps=", JSON.stringify(steps))
	_check(steps.size() == 3 and result.contract_strip.visible, "three steps on the result")
	var paid := 0
	for step in steps:
		# Midnight (UTC) during the game: it counts for the new day with its own goals.
		var stood: int = had.get(step["id"], -1) if res["contracts"]["day"] == day else 0
		_check(step["before"] == stood, "the step begins where the day stood: " + step["id"])
		if step["before"] < step["need"] and step["after"] >= step["need"]:
			paid += int(step["coins"])
	var coins := int(res.get("coins", 0))
	await _wait(func() -> bool: return _profile.balance == before + coins + paid, "wallet %d + %d + %d" % [before, coins, paid])
	print("[contracts] wallet ", before, " + ", coins, " + ", paid, " = ", _profile.balance)
	result.contract_strip.pressed.emit()
	var window := await _wait_scene("ResultContracts")
	await create_timer(1.6).timeout
	_shot("window")
	for step in steps:
		for goal in _contracts.goals:
			if goal["id"] == step["id"]:
				_check(goal["have"] == step["after"], "the day agrees with the result: " + step["id"])
	window.close_button.pressed.emit()
	await _frames(10)
	_check(result.content.visible, "back on the result")
	(result.get("home_button") as Button).pressed.emit()
	lobby = await _wait_scene("Lobby")
	var games: GamesWindow = lobby.games_window
	lobby.window_stack.open_stacked_window(games)
	await _wait(func() -> bool: return not games._tiles.is_empty(), "the list")
	await _frames(30)
	games._tiles[0].pressed.emit()
	var record := await _wait_scene("Record")
	await create_timer(1.0).timeout
	_shot("record")
	_check(DailyContracts.goals_of(record.table_view.result().get("contracts", {}).get("steps")) == steps, "the record keeps the same steps")


func _open_chest(lobby: Node) -> void:
	_check(_contracts.chest == "ready", "the chest is ready")
	var before := _profile.balance
	lobby.home_window.contracts_row.pressed.emit()
	var window := await _wait_scene("Contracts")
	await create_timer(1.6).timeout
	_shot("chest-ready")
	var claimed: Array = []
	window.online_events.ev_contracts_claimed.connect(func(coins: int) -> void: claimed.append(coins))
	window.main_button.pressed.emit()
	window.main_button.pressed.emit()
	window.chest.pressed.emit()
	# The same past the client's own lock, as a second device would.
	var client: OnlineClient = (load("res://src/features/online/online_link.tres") as OnlineLink).client
	var raw := await client.rpc_async("bc_contracts_claim", {"day": _contracts.day})
	await _wait(func() -> bool: return not claimed.is_empty(), "the claim")
	await create_timer(0.6).timeout
	_shot("chest-opening")
	await create_timer(2.0).timeout
	_shot("chest-open")
	var again := await client.rpc_async("bc_contracts_claim", {"day": _contracts.day})
	print("[contracts] chest claimed=", claimed, " second device=", raw.get("coins"), " again=", again.get("coins"), " wallet ", before, " → ", _profile.balance, " server=", again.get("balance"))
	_check(claimed.size() == 1 and int(claimed[0]) + int(raw.get("coins", 0)) == _contracts.chest_coins, "paid to one of the two")
	_check(int(again.get("coins", -1)) == 0 and int(again.get("balance", 0)) == before + _contracts.chest_coins, "paid once")
	_check(_profile.balance == before + _contracts.chest_coins, "the wallet on screen")
