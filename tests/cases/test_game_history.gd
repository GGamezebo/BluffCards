extends TestCase

## A finished game from «Игры» on the same result screen: the record as a view, the way there and
## back over the living lobby, and the results that wait unseen.

const NOW := 1798296964781


func _record(extra: Dictionary = {}) -> Dictionary:
	# Sorted by place as the server keeps them; same names and faces on purpose.
	var players: Array = []
	for row in [[2, 1, 0, 30], [0, 2, 1, 15], [3, 3, 2, 5], [1, 4, 5, 0]]:
		players.append({"name": "Лиса", "avatar": 7, "seat": row[0], "place": row[1], "minus": row[2], "coins": row[3],
			"me": row[0] == 0, "forfeit": row[0] == 1})
	return {"id": "g1", "match": "m1", "kind": "public", "mode": "quick", "size": 4, "fee": 0, "started": NOW, "ended": NOW,
		"place": 2, "coins": 15, "forfeit": false, "state": "done", "seen": false, "players": players,
		"extra": {"moment": {"packet": [21, 45, 31], "pick": 1, "rank": 11, "taken": 12, "author": 3, "checker": 0},
			"personalStats": {"passedBluffs": 7, "catches": 4, "maxPile": 0}}}.merged(extra, true)


func _paths() -> Dictionary:
	var paths := HfsmScenePaths.new()
	tree.root.add_child(paths)
	var scenes := paths.SCENES.duplicate()
	paths.queue_free()
	return scenes


func _wait(frames: int = 5) -> void:
	for i in frames:
		await tree.process_frame


func _cancel() -> void:
	for pressed in [true, false]:
		var event := InputEventAction.new()
		event.action = &"ui_cancel"
		event.pressed = pressed
		tree.root.push_input(event)
	await _wait()


## The real branch of the app's state tree with the lobby and what may come over it.
func _boot() -> HFSM:
	var app: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://src/game/hfsm/app_hfsm.json"))["App"]
	var lobby: Dictionary = app["states"]["Lobby"].duplicate(true)
	lobby["scene"] = {"id": "lobby", "async_loading": false}
	var host := Control.new()
	host.set_anchors_preset(Control.PRESET_FULL_RECT)
	tree.root.add_child(host)
	var hfsm := HFSM.new(HfsmLoader.load_tree({"App": {"states": {"Lobby": lobby}}}), {}, {"host": host, "paths": _paths()})
	hfsm.set_meta("host", host)
	return hfsm


func _shut(hfsm: HFSM) -> void:
	var host: Node = hfsm.get_meta("host")
	hfsm.clear()
	host.queue_free()
	await _wait(2)


func test_record_becomes_a_view_by_seats() -> void:
	var view := GameRecord.new(_record()).to_view()
	expect_eq([view.me, view.own, view.game], [-1, 0, "g1"], "nobody sits there, the result is about the own seat")
	expect_eq(view.result.placements, [[2], [0], [3], [1]], "places name seats, not rows of the list")
	expect_eq(view.result.prizes, {"2": 30, "0": 15, "3": 5, "1": 0}, "prizes by seat")
	expect_eq([view.seats[1].forfeit, view.seats[3].forfeit], [true, false], "who left is told by the seat")
	expect_eq(view.result.moment.author, 3, "the server's moment as it is")
	var tie := _record()
	tie.players[1].place = 1
	expect_eq(GameRecord.new(tie).to_view().result.placements, [[2, 0], [3], [1]], "a shared place")
	var series := _record({"mode": "series", "extra": {}})
	for p in series.players:
		p.minus = -1
	expect_eq(GameRecord.new(series).to_view().result.standings, [], "a tournament has no minuses")


func test_old_record_shows_only_what_it_has() -> void:
	var old := _record()
	old.erase("seen")
	for p in old.players:
		p.erase("seat")
		p.erase("coins")
	var record := GameRecord.new(old)
	expect(not record.is_unseen(), "an old game counts as opened")
	var view := record.to_view()
	expect_eq([view.own, view.result.placements], [1, [[0], [1], [2], [3]]], "rows in list order")
	expect(not view.result.has("moment"), "no seats — nobody to pin the moment on")
	expect(not view.result.has("prizes"), "unknown prizes are not made up")
	expect_eq(GameRecord.new({}).to_view().seats, [], "an empty record does not crash")


func test_unseen_row_keeps_the_place_secret() -> void:
	var record := GameRecord.new(_record())
	expect_eq(record.badge(), "Итог", "no place before it is opened")
	expect(not record.subtitle().contains("+"), "no chips either")
	record.data["seen"] = true
	expect_eq(record.badge(), "2 место", "then the place")
	expect(record.subtitle().contains("+15"), "and the chips")
	expect(not GameRecord.new(_record({"state": "playing"})).is_unseen(), "a running game has no result to open")


func _open_result(record: Dictionary) -> Node:
	var scene: Node = load("res://src/game/scenes/result/result.tscn").instantiate()
	tree.root.add_child(scene)
	var heard: Array = []
	scene.sfx.ev_played.connect(func(cue: SfxCue, _step: int) -> void: heard.append(cue))
	scene.set_meta("heard", heard)
	scene.initialize({"record": record})
	await _wait()
	return scene


func _close_result(scene: Node) -> void:
	scene.deinit()
	scene.queue_free()
	await _wait(2)


func test_history_opponent_card() -> void:
	var data := _record()
	data.players[0]["card"] = {"level": 8, "title": "", "respect": 14}
	var scene := await _open_result(data)
	var events: OnlineEvents = scene.online_events
	var sent := []
	var on_add := func(id: String) -> void: sent.append(id)
	events.ev_add_friend.connect(on_add)
	var card: ClubCard = scene.club_card
	var row: ResultRow = scene.places_box.get_child(0)
	var avatar := row.get_node("Body/Cells/Avatar/OpenCard") as Button
	expect(avatar.visible, "opponent can be opened")
	expect(not scene.places_box.get_child(1).get_node("Body/Cells/Avatar/OpenCard").visible, "no own contact")
	expect(not scene.places_box.get_child(2).get_node("Body/Cells/Avatar/OpenCard").visible, "no contact on old rows")
	avatar.pressed.emit()
	expect(card.visible and not card.reactions_button.visible and not card.menu_button.visible, "only friendship")
	expect(not row.is_open, "card does not open bonuses")
	var ask: int = scene._relation_request
	events.ev_relation.emit("game:g1:2", ClubCard.INCOMING, ask)
	expect_eq(card.relation, ClubCard.INCOMING, "incoming by original seat")
	card.friend_button.pressed.emit()
	card.friend_button.pressed.emit()
	expect_eq(sent, ["game:g1:2"], "one request, no name lookup")
	events.ev_friend_answer.emit("game:g1:2", "")
	expect(not card.friend_button.disabled, "can retry")
	card.friend_button.pressed.emit()
	card.close()
	events.ev_friend_answer.emit("game:g1:2", ClubCard.FRIEND)
	expect(not card.visible, "late answer never reopens")
	avatar.pressed.emit()
	events.ev_relation.emit("game:g1:2", ClubCard.NONE, ask)
	expect(card.friend_button.disabled and card.relation == ClubCard.FRIEND, "stale relation ignored")
	events.ev_add_friend.disconnect(on_add)
	await _close_result(scene)


func test_result_of_a_record_is_complete_and_apart_from_the_live_table() -> void:
	var live: TableView = load("res://src/common/table_view.tres")
	var kept := live.data
	live.data = {"kind": "public", "phase": "playing"}
	var online: OnlineEvents = load("res://src/game/scenes/online/online_events.tres")
	var seen: Array = []
	var note := func(id: String) -> void: seen.append(id)
	online.ev_game_seen.connect(note)
	var scene := await _open_result(_record())
	expect_eq(live.data, {"kind": "public", "phase": "playing"}, "the live view is not touched")
	scene.match_events.ev_view.emit({"kind": "friends"}, [])
	expect_eq(scene.places_box.get_child_count(), 4, "a live view does not redraw the archive")
	expect(scene.moment_block.visible, "the moment is here")
	var mine: Node = scene.places_box.get_child(1)
	expect(scene.personal_stats.visible, "own numbers in the header")
	expect_eq(mine.get_node("Body/Cells/Name").text, "Вы", "the own row")
	expect_eq(scene.places_box.get_child(0).get_node("Body/Cells/Prize").text, "+30", "prize of the winner")
	expect(scene.places_box.get_child(3).get_node("Body/Cells/Avatar").dimmed, "who left is dimmed")
	expect(not scene.places_box.get_child(0).get_node("Body/Cells/Avatar").dimmed, "the others are not")
	expect(not mine.get_node("Body/Cells/Respect").visible and not scene.headers.get_node("Respect").visible, "no dead respect buttons")
	expect(scene.date_label.visible and scene.home_button.text == "Назад", "the date and the way back")
	expect_eq(seen, ["g1"], "opened once — told once")
	await tree.create_timer(1.1).timeout
	expect_eq(scene.get_meta("heard"), [scene.lose_cue], "its first sound, but never a payout")
	await _close_result(scene)
	seen.clear()
	scene = await _open_result(_record({"seen": true}))
	expect_eq([seen, scene.get_meta("heard")], [[], []], "opened again: nothing to tell, no fanfare")
	await _close_result(scene)
	scene = await _open_result(_record({"seen": true, "extra": {}}))
	expect(not scene.moment_block.visible, "no moment — no block")
	expect(not scene.personal_stats.visible, "no numbers — no strip")
	await _close_result(scene)
	online.ev_game_seen.disconnect(note)
	live.data = kept


func test_live_result_tells_it_was_seen() -> void:
	var scene: Node = load("res://src/game/scenes/result/result.tscn").instantiate()
	scene.online_events = OnlineEvents.new()
	scene.match_events = MatchEvents.new()
	scene.table_view = TableView.new()
	var seen: Array = []
	scene.online_events.ev_game_seen.connect(func(id: String) -> void: seen.append(id))
	var left: Array = []
	scene.match_events.ev_leave.connect(func(window: String) -> void: left.append(window))
	scene.table_view.data = scene.demo_view.data.duplicate(true)
	scene.table_view.data.merge({"game": "live"}, true)
	scene.table_view.data.result["final"] = true
	tree.root.add_child(scene)
	scene.initialize({})
	expect_eq(seen, ["live"], "the result at the table counts")
	expect(not scene.date_label.visible, "no date at the table")
	scene.match_events.ev_view.emit(scene.table_view.data, [])
	expect_eq(seen.size(), 1, "a refresh does not repeat it")
	await _cancel()
	expect_eq(left, [""], "«Назад» leaves home")
	await _close_result(scene)


func test_open_from_the_list_and_back() -> void:
	var hfsm := _boot()
	hfsm.add_event("ev.open_menu")
	await _wait()
	var lobby: Node = hfsm.get_mounted_scene("Lobby")
	lobby.window_stack.open_stacked_window(lobby.games_window)
	var games: Array = []
	for i in 10:
		games.append(_record({"id": "g%d" % i, "seen": i > 1}))
	lobby.games_window.setup(games)
	var scroll := lobby.games_window.list.get_parent() as ScrollContainer
	while scroll == null:
		scroll = lobby.games_window.list.get_parent().get_parent() as ScrollContainer
	scroll.custom_minimum_size.y = 0
	await _wait()
	scroll.scroll_vertical = 60
	await _wait()
	var at := scroll.scroll_vertical
	var tile: Tile = lobby.games_window._tiles[0]
	expect(tile.marked and not lobby.games_window._tiles[2].marked, "only waiting results are marked")
	var height := tile.size.y
	tile.pressed.emit()
	await _wait()
	var record: Node = hfsm.get_mounted_scene("Record")
	expect(record != null and not lobby.content.is_visible_in_tree(), "the result over the lobby")
	expect_eq(hfsm.get_active_path().back(), "Record", "a state of its own")
	expect(not tile.marked and lobby.games_window._tiles[1].marked, "one opened, the other still waits")
	expect_eq(tile.size.y, height, "the mark does not change the row")
	await _cancel()
	expect(hfsm.get_mounted_scene("Record") == null, "«Назад» closes the result")
	expect(lobby.games_window.is_visible_in_tree(), "and only it: the list is here")
	lobby.games_window.setup(games)
	await _wait()
	expect_eq(scroll.scroll_vertical, at, "at the same place, also after a refresh")
	await _cancel()
	expect(lobby.home_window.is_visible_in_tree(), "the next one leaves the list")
	lobby.window_stack.open_stacked_window(lobby.games_window)
	lobby.games_window._tiles[1].pressed.emit()
	await _wait()
	hfsm.get_mounted_scene("Record").app_bar.ev_home.emit()
	await _wait()
	expect(lobby.home_window.is_visible_in_tree(), "the title leads home")
	await _shut(hfsm)


func test_a_table_opens_over_the_archive() -> void:
	var hfsm := _boot()
	hfsm.add_event("ev.open_menu")
	await _wait()
	hfsm.add_event("ev.open_record", {"record": _record()})
	await _wait()
	hfsm.add_event("ev.open_table")
	await _wait()
	expect(hfsm.get_mounted_scene("Record") == null and hfsm.get_mounted_scene("Lobby") == null, "both are gone")
	hfsm.add_event("ev.open_menu")
	await _wait()
	expect(hfsm.get_mounted_scene("Lobby").content.visible, "the next lobby starts clean")
	await _shut(hfsm)


func test_again_from_history() -> void:
	var hfsm := _boot()
	hfsm.add_event("ev.open_menu")
	await _wait()
	var lobby: Node = hfsm.get_mounted_scene("Lobby")
	var profile: PlayerProfile = lobby.profile
	var balance := profile.balance
	profile.balance = 1000
	var searches: Array = []
	var note := func(mode: String, size: int, fee: int) -> void: searches.append([mode, size, fee])
	lobby.online_events.ev_find_table.connect(note)
	# Records without a size are on four seats: tournaments of the time before 6 → 4.
	for step in [[_record({"mode": "series"}), null], [_record({"mode": "series", "fee": 100}), true], [_record({"mode": "series", "fee": 2500}), false], [_record({"kind": "friends"}), null]]:
		hfsm.add_event("ev.open_record", {"record": step[0]})
		await _wait()
		var scene: Node = hfsm.get_mounted_scene("Record")
		scene.again_button.pressed.emit()
		await _wait()
		if step[0].kind == "friends":
			expect(lobby.friends_window.is_visible_in_tree(), "friends: to the friends window, no dead room")
		elif step[0].fee > 0:
			expect(lobby.tournaments_window.is_visible_in_tree(), "the club: its tables")
			expect_eq(lobby.fee_dialog.visible, step[1], "asked only when the chips are enough")
			expect_eq(searches.size(), 1, "nothing is paid without a yes")
			if lobby.fee_dialog.visible:
				lobby.fee_dialog.close()
		else:
			expect_eq(searches, [["series", 6, 0]], "a free table: the same search at once")
			hfsm.add_event("ev.close_record", {"window": ""})
	lobby.online_events.ev_find_table.disconnect(note)
	profile.balance = balance
	await _shut(hfsm)


func test_badge_counts_and_home_asks_to_exit() -> void:
	var hfsm := _boot()
	hfsm.add_event("ev.open_menu")
	await _wait()
	var lobby: Node = hfsm.get_mounted_scene("Lobby")
	var exits: Array = []
	var note := func() -> void: exits.append(1)
	lobby.root_events.ev_exit.connect(note)
	expect(not lobby.unseen_badge.visible, "nothing waits — no badge")
	lobby.profile.unseen_games = 2
	lobby.profile.emit_changed()
	expect(lobby.unseen_badge.visible and lobby.unseen_badge.text == "2", "two wait")
	var button := lobby.get_node("Column/Frame/Dock/Games") as Control
	await _wait()
	expect(button.get_global_rect().encloses(lobby.unseen_badge.get_global_rect()), "the badge stays inside its button")
	var badge: Label = lobby.unseen_badge
	var offset := badge.position.x
	lobby.profile.unseen_games = 10
	lobby.profile.emit_changed()
	button.size.x += 200.0
	expect_eq(badge.position.x, offset, "badge follows the left-aligned icon, not the middle of a wide tab")
	expect_eq(badge.text, "10", "two-digit count")
	lobby.profile.unseen_games = 0
	lobby.profile.emit_changed()
	expect(not lobby.unseen_badge.visible, "opened — gone")
	hfsm.add_event("ev.open_record", {"record": _record()})
	await _wait()
	await _cancel()
	expect_eq(exits.size(), 0, "from a result «Назад» never leaves the app")
	lobby.window_stack.open_stacked_window(lobby.home_window)
	await _cancel()
	expect_eq(exits.size(), 1, "from home it may")
	lobby.root_events.ev_exit.disconnect(note)
	await _shut(hfsm)


func test_android_back_cancels_search_but_only_opens_table_menu() -> void:
	var context := AndroidContext.new()
	context._enter()
	var leaves: Array = []
	for kind in ["search", "table"]:
		var screen: Node = load("res://src/game/scenes/%s/%s.tscn" % [kind, kind]).instantiate()
		screen.match_events = MatchEvents.new()
		screen.table_view = TableView.new()
		screen.match_events.ev_leave.connect(func(window: String) -> void: leaves.append(window))
		tree.root.add_child(screen)
		screen.initialize(screen._default_data())
		await _wait()
		await _android_back()
		if kind == "search":
			expect_eq(leaves, [""], "cancel a free search once")
		else:
			expect(screen.menu_dialog.visible, "back at a table opens its menu")
			await _android_back()
			expect(not screen.menu_dialog.visible, "another back closes the table menu")
			expect_eq(leaves, [""], "back never forfeits the game")
		screen.deinit()
		screen.queue_free()
		await _wait()
	context.deinit()


func _android_back() -> void:
	tree.root.go_back_requested.emit()
	Input.flush_buffered_events()
	await _wait()
	expect(not Input.is_action_pressed("ui_cancel"), "Android releases cancel")


func test_android_back_is_cancel() -> void:
	expect(not ProjectSettings.get_setting("application/config/quit_on_go_back", true), "the system «Назад» does not kill the app")
	var hfsm := _boot()
	hfsm.add_event("ev.open_menu")
	await _wait()
	var lobby: Node = hfsm.get_mounted_scene("Lobby")
	# Wire the real platform input, but observe exit requests instead of quitting the test runner.
	var context := AndroidContext.new()
	context.sync_hfsm(hfsm)
	var exits: Array = []
	var note := func() -> void: exits.append(1)
	lobby.root_events.ev_exit.connect(note)
	lobby.window_stack.open_stacked_window(lobby.games_window)
	lobby.games_window.setup([_record()])
	lobby.games_window._tiles[0].pressed.emit()
	await _wait()
	expect(hfsm.get_mounted_scene("Record") != null, "archive opened")
	await _android_back()
	expect(hfsm.get_mounted_scene("Record") == null and lobby.games_window.is_visible_in_tree(), "back to games")
	lobby.settings_button.pressed.emit()
	await _wait()
	expect(lobby.settings_dialog.visible, "dialog over games")
	await _android_back()
	expect(not lobby.settings_dialog.visible and lobby.games_window.is_visible_in_tree(), "back dismisses only the dialog")
	await _android_back()
	expect(lobby.home_window.is_visible_in_tree(), "back to home")
	expect_eq(exits.size(), 0, "no premature exit")
	await _android_back()
	expect_eq(exits.size(), 1, "only home requests exit")
	context.deinit()
	expect(not tree.root.go_back_requested.is_connected(context._on_back), "Android input disconnected")
	lobby.root_events.ev_exit.disconnect(note)
	await _shut(hfsm)
