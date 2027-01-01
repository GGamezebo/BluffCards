extends SceneTree

## Offline visual review: godot --path . --script res://tests/e2e/ui_layout_preview.gd
## Every screen (lobby and its windows, search, room, table, result + its «Момент партии» variants) on its demo view at small phone, phone,
## tablet and PC sizes, plus the sound settings over the lobby and the table (music off at 40%,
## sounds on at 80%; the player's saved settings are not touched) → build/ui-layout/<screen>-<w>x<h>.png; no server or account is needed.
## `-- --sizes=1280x800,1920x1080` shoots only these sizes (several copies may run side by side).
## Tables: 4 players (`table`, `table-open`, dialogs) and 6 players (`table-6`, `table-6-open`).
const SIZES: Array[Vector2i] = [Vector2i(320, 568), Vector2i(390, 844), Vector2i(768, 1024), Vector2i(1024, 768), Vector2i(1280, 800), Vector2i(1920, 1080)]
const SCREENS: Array[String] = ["lobby", "search", "room", "table", "result"]
const LeadersDemo := preload("res://tests/e2e/leaders_demo.gd")
## Lobby windows shot after home (home itself is the `lobby` shot).
const LOBBY_WINDOWS: Array[String] = ["tournaments", "friends", "games", "join", "leaders", "account"]

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	DirAccess.make_dir_recursive_absolute("res://build/ui-layout")
	for dimensions in _sizes():
		root.size = dimensions
		for kind in SCREENS:
			var scene: Node = load("res://src/game/scenes/%s/%s.tscn" % [kind, kind]).instantiate()
			root.add_child(scene)
			scene.initialize(scene._default_data())
			await create_timer(0.6).timeout
			await _shot(kind, dimensions)
			if kind == "lobby" or kind == "table":
				await _shot_settings(scene, kind, dimensions)
			if kind == "lobby":
				for window in LOBBY_WINDOWS:
					scene.window_stack.open_stacked_window(scene.get(window + "_window"))
					if window == "leaders":
						scene.leaders_window.setup(LeadersDemo.answer("season", "all", "far"))
					await create_timer(0.3).timeout
					await _shot("lobby-" + window, dimensions)
					if window == "games":
						await _shot_games(scene, dimensions)
			elif kind == "table":
				var view: Dictionary = scene.demo_view.data.duplicate(true)
				view["hand"] = range(39)
				view["deal"]["phase"] = "open"
				scene.match_events.ev_view.emit(view.duplicate(true), [])
				await create_timer(0.3).timeout
				await _shot("table-open", dimensions)
				await _shot_table_dialogs(scene, dimensions)
			elif kind == "result":
				await _shot_result_moments(scene, dimensions)
			var demo: Dictionary = scene.demo_view.data if kind == "table" else {}
			scene.deinit()
			scene.queue_free()
			await process_frame
			if kind == "table":
				await _shot_watcher(demo, dimensions)
				await _shot_big_tables(demo, dimensions)
	quit()

## Sizes of `--sizes=`, or all of them.
func _sizes() -> Array[Vector2i]:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--sizes="):
			var chosen: Array[Vector2i] = []
			for item in arg.trim_prefix("--sizes=").split(","):
				var parts := item.split("x")
				chosen.append(Vector2i(int(parts[0]), int(parts[1])))
			return chosen
	return SIZES


## The demo view with `count` seats: the extra players copy the second seat.
static func table_with_seats(demo: Dictionary, count: int) -> Dictionary:
	var view: Dictionary = demo.duplicate(true)
	while view["seats"].size() < count:
		var seat: Dictionary = view["seats"][1].duplicate(true)
		seat["seat"] = view["seats"].size()
		seat["name"] = "Игрок %d" % (view["seats"].size() + 1)
		view["seats"].append(seat)
	return view


## The table as its former player sees it: a bot sits on seat 0 and has just claimed three kings,
## the second player has surrendered and their bot plays the cards out.
func _shot_watcher(demo: Dictionary, dimensions: Vector2i) -> void:
	var view: Dictionary = demo.duplicate(true)
	view.merge({"me": -1, "own": 0, "leave": "free", "hand": [], "mode": "series"}, true)
	view["deal"].merge({"last": 0, "actor": 2}, true)
	view["seats"][0].merge({"left": true, "bot": true}, true)
	view["seats"][1].merge({"left": true, "alive": false}, true)
	var table := await _open_table(view)
	await _shot("table-watch", dimensions)
	table.deinit()
	table.queue_free()
	await process_frame


## A table of 6 players with 39 cards in hand, its own table (opened after the 4-player one is gone:
## they share `MatchEvents`).
func _shot_big_tables(demo: Dictionary, dimensions: Vector2i) -> void:
	var big: Dictionary = table_with_seats(demo, 6)
	big["hand"] = range(39)
	var table := await _open_table(big)
	await _shot("table-6", dimensions)
	big["deal"]["phase"] = "open"
	table.match_events.ev_view.emit(big.duplicate(true), [])
	await create_timer(0.3).timeout
	await _shot("table-6-open", dimensions)
	table.deinit()
	table.queue_free()
	await process_frame


## «Момент партии» variants of the result (the plain `result` shot has the demo moment of 4 seats):
## none, a tie, 6 seats with a long packet and long names.
func _shot_result_moments(result: Node, dimensions: Vector2i) -> void:
	var demo: Dictionary = result.demo_view.data
	var none: Dictionary = demo.duplicate(true)
	none.result.erase("moment")
	var tie: Dictionary = demo.duplicate(true)
	tie.result.merge({"placements": [[3, 0], [1], [2]], "place": 1}, true)
	var six: Dictionary = table_with_seats(demo, 6)
	six.seats[3].name = "Константин Длинноимённый"
	six.seats[0].name = "Гость Очень Длинный"
	six.result.merge({"placements": [[3], [0], [1], [2], [4], [5]], "standings": six.result.standings + [{"seat": 4, "minus": 0}, {"seat": 5, "minus": 0}]}, true)
	six.result.moment = {"author": 3, "checker": 1, "pick": 6, "rank": 4, "taken": 31, "packet": [0, 4, 8, 12, 20, 24, 17, 28, 32]}
	for step in [["result-none", none], ["result-tie", tie], ["result-6-long", six]]:
		result.table_view.set_view((step[1] as Dictionary).duplicate(true))
		result.match_events.ev_view.emit(result.table_view.data, [])
		await create_timer(0.1).timeout
		# Scrolled to the end: the moment sits under the places on a phone.
		(result.get_node("Column/Frame/Paper/Scroll") as ScrollContainer).scroll_vertical = 100000
		await create_timer(0.8).timeout
		await _shot(step[0], dimensions)


## A table scene opened on `view` as its first view (the way a match of that size opens).
func _open_table(view: Dictionary) -> Node:
	var scene: Node = load("res://src/game/scenes/table/table.tscn").instantiate()
	scene.demo_view = TableView.new()
	scene.demo_view.data = view.duplicate(true)
	root.add_child(scene)
	scene.initialize(scene._default_data())
	await create_timer(0.6).timeout
	return scene


func _shot(label: String, dimensions: Vector2i) -> void:
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("res://build/ui-layout/%s-%dx%d.png" % [label, dimensions.x, dimensions.y])


## Table dialogs and the reactions sheet, each opened the way the table opens it.
func _shot_table_dialogs(table: Node, dimensions: Vector2i) -> void:
	var seat := int((table.table_view.seats()[1] as Dictionary).get("seat", 1))
	var steps: Array = [
		["menu", func() -> void: table._open_menu()],
		["player", func() -> void: table._open_player(seat)],
		["leave", func() -> void: table._open_leave()],
		["surrender", func() -> void:
			table.table_view.data["leave"] = "surrender"
			table._open_leave()],
		["eliminated", func() -> void:
			table.table_view.data.merge({"leave": "free", "mode": "series"}, true)
			table._open_leave()],
		["out", func() -> void: table.watch_dialog.open_dialog("Вы вышли из раздачи", "Колода и рука пусты. Ваши минусы: −1. Дождитесь конца раздачи.", "Наблюдать за столом", table.LEAVE_FREE)],
		["away", func() -> void: table.away_dialog.open_dialog("Вы отошли", "Два хода подряд пропущены. За вас играет бот, пока вы не вернётесь.", "Я тут")],
		["offline", func() -> void: table.offline_dialog.open_dialog("Связь потеряна", "Возвращаемся к столу. Пока вас нет, за вас ходит бот.")],
		["round", func() -> void: table._open_round()],
		["reactions", func() -> void: table._open_reactions()],
		["reactions-catalog", func() -> void:
			table._open_reactions()
			table.reactions_sheet.scroll.set_deferred("scroll_vertical", 100000)],
		["aim", func() -> void: table._start_aim(0)],
	]
	for step in steps:
		(step[1] as Callable).call()
		await create_timer(0.35).timeout
		await _shot("table-%s" % step[0], dimensions)
		for dialog in [table.menu_dialog, table.club_card, table.leave_dialog, table.away_dialog, table.offline_dialog, table.round_dialog, table.watch_dialog]:
			dialog.close()
		table.reactions_sheet.hide()
		table.reaction_aim.cancel()


## «Игры» with a row of every state and the badge, then finished games on the result screen.
func _shot_games(lobby: Node, dimensions: Vector2i) -> void:
	var now := int(Time.get_unix_time_from_system() * 1000.0)
	var players: Array = [
		{"name": "Марго", "place": 1, "minus": 0, "avatar": 3, "coins": 30},
		{"name": "Игрок 417", "place": 2, "minus": 1, "me": true, "avatar": 0, "coins": 15},
		{"name": "Константин Длинноимённый", "place": 3, "minus": 2, "avatar": 7, "coins": 5},
		{"name": "Лиса", "place": 4, "minus": 4, "forfeit": true, "avatar": 12, "coins": 0},
	]
	var base := {"match": "m", "kind": "public", "mode": "quick", "size": 4, "fee": 0, "started": now, "place": 2, "coins": 15, "players": players}
	var games: Array = [
		base.merged({"state": "watch", "coins": 0}, true), base.merged({"state": "playing", "coins": 0, "mode": "series", "fee": 100}, true),
		base.merged({"state": "seated", "coins": 0, "kind": "friends", "size": 6}, true),
		base.merged({"state": "done", "seen": false}, true), base.merged({"state": "done"}, true), base.merged({"state": "done", "seen": false, "mode": "series", "fee": 100, "started": now - 90000000}, true),
		base.merged({"state": "aborted", "coins": 0, "mode": "series", "started": now - 900000000}, true),
	]
	lobby.games_window.setup(games)
	lobby._show_unseen(2)
	await create_timer(0.3).timeout
	await _shot("lobby-games-list", dimensions)
	await _shot_records(players, base, dimensions)


## Finished games from «Игры» on the result screen: with the moment and own numbers, without them,
## six players, a tie.
func _shot_records(players: Array, base: Dictionary, dimensions: Vector2i) -> void:
	for i in players.size():
		players[i]["seat"] = i
	var extra := {"moment": {"packet": [21, 45, 31], "pick": 1, "rank": 11, "taken": 12, "author": 0, "checker": 1},
		"personalStats": {"passedBluffs": 7, "catches": 4, "maxPile": 18}}
	var six: Array = players.duplicate(true)
	six.append({"name": "Дмитрий", "place": 5, "minus": 5, "avatar": 20, "coins": 0, "seat": 4})
	six.append({"name": "Ира", "place": 6, "minus": 11, "avatar": 25, "coins": 0, "seat": 5})
	var tie: Array = players.duplicate(true)
	tie[1]["place"] = 1
	var done := base.merged({"state": "done", "ended": base["started"]}, true)
	for step in [["full", {"extra": extra}], ["plain", {}], ["six", {"size": 6, "players": six, "extra": extra}],
			["tie", {"players": tie, "place": 1, "coins": 23}]]:
		var scene: Node = load("res://src/game/scenes/result/result.tscn").instantiate()
		root.add_child(scene)
		scene.initialize({"record": done.merged(step[1], true)})
		await create_timer(1.6).timeout
		await _shot("record-%s" % step[0], dimensions)
		scene.deinit()
		scene.queue_free()
		await process_frame


## The settings dialog as the right screen of the concept: music muted at 40%, sounds at 80%.
func _shot_settings(scene: Node, kind: String, dimensions: Vector2i) -> void:
	var levels := AudioLevels.new()
	levels.save_path = "user://ui_preview_audio.cfg"
	levels.ensure_loaded()
	levels.set_level("Music", 0.4)
	levels.toggle("Music")
	levels.set_level("SFX", 0.8)
	var dialog: SettingsDialog = scene.settings_dialog
	var saved_levels := dialog.levels
	dialog.levels = levels
	dialog.open_settings()
	await create_timer(0.35).timeout
	await _shot("%s-settings" % kind, dimensions)
	dialog.levels = saved_levels
	dialog.hide()
	saved_levels.apply()
