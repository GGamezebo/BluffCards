extends TestCase

## The screen a server view opens: the own seat plays, a player who left watches, a guest of a
## friends room who never had a seat waits in the room. Leaving the table asks first unless
## nothing is at stake.


func test_screen_of_a_view() -> void:
	var context: Node = load("res://src/game/scenes/match_session/match_session.tscn").instantiate()
	for case in [
		["public", "playing", 0, 0, "ev.open_table"],
		["public", "playing", -1, 0, "ev.open_watch"],
		["public", "finished", -1, 0, "ev.open_result"],
		["friends", "interlude", -1, 2, "ev.open_watch"],
		["friends", "playing", -1, -1, "ev.open_room"],
		["friends", "waiting", -1, 2, "ev.open_room"],
	]:
		var view := {"kind": case[0], "phase": case[1], "me": case[2], "own": case[3]}
		expect_eq(context.call("_screen_for", view), case[4], "screen of %s" % view)
	context.free()


func test_leave_asks_unless_nothing_is_at_stake() -> void:
	var viewport := SubViewport.new()
	viewport.size = Vector2i(720, 1280)
	tree.root.add_child(viewport)
	var table: Node = load("res://src/game/scenes/table/table.tscn").instantiate()
	viewport.add_child(table)
	table.initialize(table._default_data())
	var left: Array[String] = []
	table.match_events.ev_leave.connect(func(window: String) -> void: left.append(window))
	var view: Dictionary = table.table_view.data.duplicate(true)
	for case in [
		["quick", 0, -1, "forfeit", "Покинуть стол?"],
		["series", 0, -1, "surrender", "Сдаться?"],
		["series", 0, -1, "free", "Покинуть стол?"],
		["quick", 0, -1, "free", ""],
		["series", -1, 0, "free", ""],
	]:
		left.clear()
		table.table_view.data = view.merged({"mode": case[0], "me": case[1], "own": case[2], "leave": case[3]}, true)
		table._open_leave()
		var dialog := table.leave_dialog as ModalDialog
		var asked: String = dialog.title_label.text if dialog.visible else ""
		expect_eq(asked, case[4], "leave %s me=%d %s" % [case[0], case[1], case[3]])
		expect_eq(left.size(), 0 if dialog.visible else 1, "leaves at once only without a question")
		dialog.close()
	table.deinit()
	viewport.queue_free()
	await tree.process_frame

func test_finish_waits_for_final_exit_then_routes_once() -> void:
	var session: Node = load("res://src/game/scenes/match_session/match_session.tscn").instantiate()
	tree.root.add_child(session)
	session.initialize({})
	var table: Node = load("res://src/game/scenes/table/table.tscn").instantiate()
	tree.root.add_child(table)
	table.initialize(table._default_data())
	session._screen = "ev.open_table"
	var final_view: Dictionary = table.table_view.data.duplicate(true)
	final_view.phase = "finished"
	final_view.deal.phase = "done"
	final_view.hand = []
	final_view.seats[0].out = true
	final_view.seats[0].cards = 0
	final_view.result = {"place": 1, "placements": [[0],[1],[2],[3]], "final": true}
	session.table_view.set_view(final_view)
	var requests := []
	var record_request := func() -> void: requests.append(1)
	session.match_events.ev_finish_table.connect(record_request)
	session.match_events.ev_view.emit(final_view, [{"t":"out", "seat":0, "count":1}])
	session._route(final_view)
	session.match_events.ev_view.emit(final_view, [])
	session._route(final_view)
	expect(table._busy, "the last exit is still playing")
	expect_eq(session._screen, "ev.open_table", "no early transition")
	await tree.create_timer(0.65).timeout
	expect_eq(session._screen, "ev.open_table", "the fade starts after the exit")
	await tree.create_timer(0.65).timeout
	expect_eq(session._screen, "ev.open_result", "the result follows the final animation")
	expect_eq(requests.size(), 1, "duplicate snapshots trigger only one transition")
	session.match_events.ev_finish_table.disconnect(record_request)
	table.deinit()
	table.queue_free()
	session.deinit()
	session.queue_free()
	await tree.process_frame


func test_direct_result_skips_table_fade() -> void:
	var session: Node = load("res://src/game/scenes/match_session/match_session.tscn").instantiate()
	tree.root.add_child(session)
	session.initialize({})
	session._route({"kind":"public", "phase":"finished", "me":0})
	expect_eq(session._screen, "ev.open_result", "a finished match opens directly")
	session.deinit()
	session.queue_free()
	await tree.process_frame


func test_turn_plate_words() -> void:
	var table: Node = load("res://src/game/scenes/table/table.tscn").instantiate()
	tree.root.add_child(table)
	table.initialize(table._default_data())
	for case in [
		["public", "reply", {}, "Ваш ход"],
		["public", "open", {}, "Ваш ход"],
		["lesson", "reply", {"ask": true}, "Открой или клади"],
		["lesson", "open", {"ask": true}, "Положи карты"],
	]:
		table._view.set_view({"kind": case[0], "phase": "playing", "me": 0, "lesson": case[2], "deal": {"phase": case[1], "actor": 0}})
		expect_eq(table._label_for(table._view), case[3], "plate of %s %s %s" % [case[0], case[1], case[2]])
	table.deinit()
	table.queue_free()
	await tree.process_frame


## The table of the first mission waits for Masha's words, then takes any move; its deck has few ranks.
func test_lesson_table_waits_and_then_takes_any_move() -> void:
	var table: Node = load("res://src/game/scenes/table/table.tscn").instantiate()
	tree.root.add_child(table)
	table.initialize(table._default_data())
	var data: Dictionary = table.demo_view.data.duplicate(true)
	data.merge({"kind": "lesson", "hand": [36, 40, 44, 48], "lesson": {"ask": false, "cue": [], "ranks": [9, 10, 11, 12]}}, true)
	table._apply(data)
	expect(not table._can_check() and not table._can_select(), "nothing to do while Masha speaks")
	expect(not table.lesson_cue.visible, "and no caption")
	data.lesson = {"ask": true, "cue": [{"text": "Веришь?", "light": ""}], "ranks": [9, 10, 11, 12]}
	table._apply(data)
	expect(table._can_check() and table._can_select(), "a check or a transfer")
	expect(table.lesson_cue.visible, "the caption asks")
	data.deal.phase = "open"
	table._apply(data)
	expect(table.picker.visible, "the ranks to name")
	for row: RankRow in [table.picker, table.rank_strip]:
		var shown := row._buttons.filter(func(button: Button) -> bool: return button.visible)
		expect_eq(shown, row._buttons.slice(9), "only the ranks of the small deck")
	data.lesson.ask = false
	table._apply(data)
	expect(not table.picker.visible, "not before Masha is silent")
	data.kind = "public"
	data.deal.min_rank = 4.0
	table._apply(data)
	for row: RankRow in [table.picker, table.rank_strip]:
		var visible_ranks := row._buttons.filter(func(button: Button) -> bool: return button.visible)
		expect_eq(visible_ranks, row._buttons.slice(4), "short table only offers six through ace")
	data.deal.erase("min_rank")
	table._apply(data)
	expect(table.picker._buttons.all(func(button: Button) -> bool: return button.visible), "all 13 at an ordinary table")
	table.deinit()
	table.queue_free()
	await tree.process_frame


func test_leave_cancels_pending_result() -> void:
	var session: Node = load("res://src/game/scenes/match_session/match_session.tscn").instantiate()
	session.match_events = MatchEvents.new()
	session.table_view = TableView.new()
	tree.root.add_child(session)
	session.initialize({})
	session._screen = "ev.open_watch"
	session.match_events.ev_finish_table.connect(func() -> void: pass, CONNECT_ONE_SHOT)
	var view := {"phase":"finished", "kind":"public", "me":-1, "own":2}
	session.table_view.set_view(view)
	session._route(view)
	expect(session._finish_timeout != null, "watching table gets time to settle")
	session._leave("")
	session.match_events.ev_table_finished.emit()
	expect(session._finish_timeout == null, "leave cancels the fallback")
	expect_eq(session._screen, "ev.open_watch", "late callback does not replace the lobby with results")
	session.deinit()
	session.queue_free()
	await tree.process_frame
