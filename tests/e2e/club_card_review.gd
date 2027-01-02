extends SceneTree

## The club card offline over the real table, and the choice of a title in the account:
## godot --path . --script res://tests/e2e/club_card_review.gd [-- --sizes=390x844,1280x800 --only=card,report] → build/club-card/
## Shots: card (4 seats, title), six (6 seats, long name, no title, long minus row, level 100), plain (an older
## server), sent / incoming / friend / asking, muted, report, chosen (a reason and the block), room (named bot), title (account), settings and blocked (the list);
## mock = the data of the approved picture (.claude/plans/progress/refs/club-card.png), tilt-* = the city at the
## ends of its path. Compare with the picture: --sizes=852x1846 --only=mock, then python build/compare_card.py.

const OUT := "res://build/club-card"
const Preview := preload("res://tests/e2e/ui_layout_preview.gd")

var _sizes: Array[Vector2i] = [Vector2i(320, 568), Vector2i(390, 844), Vector2i(1280, 800)]
var _only: PackedStringArray = []


func _initialize() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--sizes="):
			_sizes.clear()
			for item in arg.trim_prefix("--sizes=").split(","):
				_sizes.append(Vector2i(int(item.get_slice("x", 0)), int(item.get_slice("x", 1))))
		elif arg.begins_with("--only="):
			_only = arg.trim_prefix("--only=").split(",")
	_run.call_deferred()


func _run() -> void:
	DirAccess.make_dir_recursive_absolute(OUT)
	for dimensions in _sizes:
		root.size = dimensions
		await _table(dimensions, 4, "public", ["card", "asking", "sent", "incoming", "friend", "muted", "report", "chosen", "plain"])
		await _mock(dimensions)
		await _table(dimensions, 6, "public", ["six"])
		await _table(dimensions, 4, "friends", ["room"])
		await _account(dimensions)
		await _blocked(dimensions)
	quit()


func _wanted(shot: String) -> bool:
	return _only.is_empty() or shot in _only


func _table(dimensions: Vector2i, seats: int, kind: String, shots: Array) -> void:
	if not shots.any(_wanted):
		return
	var table: Node = load("res://src/game/scenes/table/table.tscn").instantiate()
	table.online_events = OnlineEvents.new()
	root.add_child(table)
	table.initialize(table._default_data())
	var view := Preview.table_with_seats(table.demo_view.data, seats)
	view["kind"] = kind
	view["size"] = seats
	view["seats"][1].merge({"minus": range(9), "name": "Александра Великол", "level": 100, "title": "", "respect": 1270, "avatar": 22, "cards": 13}, true)
	view["seats"][2].merge({"bot": kind == "friends"}, true)
	view["seats"][3].merge({"level": 18, "title": "virtuoso", "respect": 127, "minus": [4, 11]}, true)
	view["seats"][1]["cups"] = {"0": 128, "100": 45, "500": 8, "2500": 3, "10000": 2, "50000": 1}
	view["seats"][3]["cups"] = {"100": 12, "2500": 3, "50000": 1}
	table.match_events.ev_view.emit(view, [])
	await create_timer(0.5).timeout
	var card: ClubCard = table.club_card
	for shot: String in shots:
		if not _wanted(shot):
			continue
		var seat := {"six": 1, "plain": 2, "room": 2}.get(shot, 3) as int
		var id := str(view["seats"][seat]["id"])
		table._relations[id] = shot if shot in ["sent", "incoming", "friend"] else "none"
		table._open_player(seat)
		match shot:
			"asking":
				card.friend_button.pressed.emit()
			"muted":
				card.reactions_button.pressed.emit()
			"report":
				card.menu_button.pressed.emit()
			"chosen":
				card.menu_button.pressed.emit()
				card.report_reasons[1].button_pressed = true
				card.report_reasons[1].pressed.emit()
				card.block_check.button_pressed = true
		await create_timer(0.35).timeout
		await _shot(shot, dimensions)
		if shot == "muted":
			card.reactions_button.pressed.emit()
		card.close()
		table._asking.clear()
	table.deinit()
	table.queue_free()
	await process_frame


## The table and the card as on the approved picture; the number exists only here.
func _mock(dimensions: Vector2i) -> void:
	var leans := {"mock": Vector2.ZERO, "tilt-centre": Vector2.ZERO, "tilt-left": Vector2.LEFT, "tilt-right": Vector2.RIGHT, "tilt-up": Vector2.UP, "tilt-down": Vector2.DOWN}
	if not leans.keys().any(_wanted):
		return
	var table: Node = load("res://src/game/scenes/table/table.tscn").instantiate()
	table.online_events = OnlineEvents.new()
	root.add_child(table)
	table.initialize(table._default_data())
	var view: Dictionary = table.demo_view.data.duplicate(true)
	view["seats"][3].merge({"level": 18, "title": "virtuoso", "respect": 127, "minus": [11]}, true)
	table.match_events.ev_view.emit(view, [])
	await create_timer(0.5).timeout
	var card: ClubCard = table.club_card
	# The review's own lean: the pointer of this computer must not move the picture.
	var tilt := Tilt.new()
	card.tilt.watch(card, false)
	card.tilt = tilt
	table._relations["u3"] = "none"
	for shot: String in leans:
		if not _wanted(shot):
			continue
		table.match_events.ev_view.emit(view.duplicate(true), [])
		await process_frame
		table._open_player(3)
		card.show_player({"name": "Маша", "avatar": 1, "title": "Виртуоз", "level": 18, "respect": 127, "cards": 2, "minus": 1, "number": "004 728"})
		for i in 60:
			tilt.leaned(leans[shot], 0.1)
		await create_timer(0.35).timeout
		await _shot(shot, dimensions)
		card.close()
	table.deinit()
	table.queue_free()
	await process_frame


func _account(dimensions: Vector2i) -> void:
	if not _wanted("title"):
		return
	var lobby: Node = load("res://src/game/scenes/lobby/lobby.tscn").instantiate()
	lobby.online_events = OnlineEvents.new()
	lobby.profile = PlayerProfile.new()
	root.add_child(lobby)
	lobby.initialize(lobby._default_data())
	lobby.profile.apply({"user_id": "me", "name": "Маша", "named": true, "visited": true, "lesson_done": true, "completed_games": 2,
		"level": 12, "level_xp": 210, "level_xp_need": 375, "title": "sharper", "title_auto": false, "avatar": 1,
		"level_items": [{"level": 2, "kind": "title", "id": "guest"}, {"level": 5, "kind": "title", "id": "regular"}, {"level": 10, "kind": "title", "id": "sharper"}]})
	lobby.window_stack.open_stacked_window(lobby.account_window)
	await create_timer(0.4).timeout
	await _shot("account", dimensions)
	lobby.account_window.title_button.pressed.emit()
	await create_timer(0.35).timeout
	await _shot("title", dimensions)
	lobby.deinit()
	lobby.queue_free()
	await process_frame


func _blocked(dimensions: Vector2i) -> void:
	if not _wanted("blocked"):
		return
	var lobby: Node = load("res://src/game/scenes/lobby/lobby.tscn").instantiate()
	lobby.online_events = OnlineEvents.new()
	root.add_child(lobby)
	lobby.initialize(lobby._default_data())
	lobby.settings_button.pressed.emit()
	await create_timer(0.35).timeout
	await _shot("settings", dimensions)
	lobby.settings_dialog.blocked_button.pressed.emit()
	lobby.online_events.ev_blocked.emit({"players": [{"id": "a", "name": "Хитрый Лис", "avatar": 7}, {"id": "b", "name": "Александра Великолепная", "avatar": 22}, {"id": "c", "name": "Max", "avatar": 31}]})
	await create_timer(0.35).timeout
	await _shot("blocked", dimensions)
	for id: String in ["a", "b", "c"]:
		lobby.online_events.ev_unblocked.emit(id, true)
	await create_timer(0.1).timeout
	await _shot("blocked-empty", dimensions)
	lobby.deinit()
	lobby.queue_free()
	await process_frame


func _shot(label: String, dimensions: Vector2i) -> void:
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("%s/%s-%dx%d.png" % [OUT, label, dimensions.x, dimensions.y])
