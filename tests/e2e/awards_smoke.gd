extends "res://tests/e2e/play_smoke.gd"

## Live «Бонусы мастерства» against a LOCAL server: plays a public quick game to its end (own hand only,
## random checks, one lost connection after the first bonus with --drop), prints the awards seen and checks the wallet and the record in «Игры». Two copies with
## different --profile, the second a few seconds later, meet at one table:
##   godot --path . --script res://tests/e2e/awards_smoke.gd -- --profile=a --shots=<dir>
## Compare the `[award] result` lines of both logs: the same game must list the same awards.

var _seen_foreign := 0
var _own_events := 0
var _bonus := 0
var _views := 0
## Views seen when the connection was cut, -1 = not cut yet.
var _dropped_at := -1


func _run() -> void:
	_started_ms = Time.get_ticks_msec()
	DisplayServer.window_set_size(Vector2i(390, 844))
	var profile := load("res://src/common/player_profile.tres") as PlayerProfile
	var view := load("res://src/common/table_view.tres") as TableView
	_main = (load("res://main.tscn") as PackedScene).instantiate()
	root.add_child(_main)
	current_scene = _main
	var lobby := await _wait_scene("Lobby")
	await _wait(func() -> bool: return profile.signed_in, "sign in")
	await _frames(30)
	if lobby.name_dialog.visible:
		lobby.name_dialog.close_button.pressed.emit()
	var before := profile.balance
	lobby.home_window.quick_cards[0].play_button.pressed.emit()
	var table := await _wait_scene("Table", 90.0)
	table.match_events.ev_view.connect(_on_view)
	table.award_fx.ev_shown.connect(func() -> void:
		await create_timer(0.35).timeout
		_shot("flash"))
	await _wait(func() -> bool: return view.phase() == "playing" and not table.get("_busy"), "the deal")
	await _play(table, view)
	var result := await _wait_scene("Result", 90.0)
	await create_timer(1.6).timeout
	_shot("result")
	var res := view.result()
	print("[award] result game=", view.data.get("game"), " me=", view.me(), " awards=", JSON.stringify(res.get("awards", {}), "", true), " prizes=", JSON.stringify(res.get("prizes", {}), "", true))
	print("[award] own events=", _own_events, " foreign=", _seen_foreign)
	var coins := int(res.get("coins", 0))
	(result.get("home_button") as Button).pressed.emit()
	lobby = await _wait_scene("Lobby")
	await _wait(func() -> bool: return profile.balance == before + coins, "wallet %d + %d" % [before, coins])
	print("[award] wallet ", before, " + ", coins, " = ", profile.balance)
	var games: GamesWindow = lobby.games_window
	lobby.window_stack.open_stacked_window(games)
	await _wait(func() -> bool: return not games._tiles.is_empty(), "the list")
	await _frames(30)
	games._tiles[0].pressed.emit()
	var record := await _wait_scene("Record")
	await create_timer(1.6).timeout
	_shot("record")
	print("[award] record awards=", JSON.stringify(record.table_view.result().get("awards", {}), "", true))
	var same: bool = str(record.table_view.result().get("awards", {}).size()) == str((res.get("awards", {}) as Dictionary).size())
	_main.queue_free()
	await create_timer(1.0).timeout
	print("[e2e] OK" if same and _seen_foreign == 0 else "[e2e] FAIL")
	quit(0 if same and _seen_foreign == 0 else 1)


func _on_view(data: Dictionary, events: Array) -> void:
	_views += 1
	if _dropped_at >= 0 and _views == _dropped_at + 1:
		print("[award] after reconnect: bonus ", _bonus, " → ", data.get("bonus"), " events=", events.size())
	_bonus = int(data.get("bonus", 0))
	for e: Dictionary in events:
		if str(e.get("t", "")) == "award":
			if int(e.get("seat", -1)) == int(data.get("me", -2)):
				_own_events += 1
			else:
				_seen_foreign += 1
	if str(data.get("phase", "")) == "playing" and data.get("result") is Dictionary and data["result"].has("awards"):
		_seen_foreign += 1


## Half of the replies are checks, the rest pass on one to four cards: enough verdicts for a few awards.
func _play(table: Node, view: TableView) -> void:
	# A reconnect clears the view for a moment: only a finished one ends the game.
	while view.phase() != "finished":
		_guard()
		await _frames(6)
		if not is_instance_valid(table) or not table.is_inside_tree():
			# Back after a lost connection: the table is a new scene.
			var hfsm: HFSM = _main.get_hfsm()
			table = hfsm.get_mounted_scene("Table") if hfsm != null else null
			continue
		if "--drop" in OS.get_cmdline_user_args() and _dropped_at < 0 and _own_events > 0 and not table.get("_busy"):
			_dropped_at = _views
			(load("res://src/features/online/online_link.tres") as OnlineLink).socket.close()
			await create_timer(3.0).timeout
			_shot("reconnected")
		if table.get("_away") and not table.get("_return_pending"):
			(table.get("away_dialog") as ModalDialog).primary_button.pressed.emit()
			continue
		if table.get("_busy") or not table._my_turn() or view.deal_phase() not in ["open", "reply"]:
			continue
		var deal := str(view.data.get("deal", {}))
		if view.deal_phase() == "reply" and (randf() < 0.5 or bool(view.data["deal"].get("mandatory", false)) or view.hand().is_empty()):
			(table.trick.backs.get_child(0) as CardBack).pressed.emit()
		else:
			var picked: Array[int] = []
			picked.assign(view.hand().slice(0, randi_range(1, 4)))
			table.hand.setup(view.hand(), true, picked)
			table.hand.ev_selection_changed.emit(picked)
			if view.deal_phase() == "open":
				table.picker.ev_rank_pressed.emit(Cards.rank_of(picked[0]))
			await _frames(2)
			(table.get("declare_button") as Button).pressed.emit()
		var start := Time.get_ticks_msec()
		while str(view.data.get("deal", {})) == deal and view.phase() == "playing" and Time.get_ticks_msec() - start < 12000:
			await process_frame
