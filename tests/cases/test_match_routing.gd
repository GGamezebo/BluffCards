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


func test_direct_result_and_lesson_skip_table_fade() -> void:
	var session: Node = load("res://src/game/scenes/match_session/match_session.tscn").instantiate()
	tree.root.add_child(session)
	session.initialize({})
	session._route({"kind":"public", "phase":"finished", "me":0})
	expect_eq(session._screen, "ev.open_result", "a finished match opens directly")
	session._route({"kind":"lesson", "phase":"finished", "me":0})
	expect_eq(session._screen, "ev.open_table", "the lesson keeps its own ending")
	session.deinit()
	session.queue_free()
	await tree.process_frame


func test_lesson_reply_asks_to_open_a_card_but_public_keeps_your_turn() -> void:
	var table: Node = load("res://src/game/scenes/table/table.tscn").instantiate()
	tree.root.add_child(table)
	table.initialize(table._default_data())
	for case in [
		["lesson", "reply", "Проверь Машу"],
		["public", "reply", "Ваш ход"],
		["lesson", "open", "Ваш ход"],
	]:
		var view := TableView.new()
		view.set_view({"kind": case[0], "phase": "playing", "me": 0, "deal": {"phase": case[1], "actor": 0}})
		expect_eq(table._label_for(view), case[2], "plate of %s %s" % [case[0], case[1]])
	table.deinit()
	table.queue_free()
	await tree.process_frame


func test_story_keeps_one_table_and_finishes_inside_the_footer() -> void:
	var table: Node = load("res://src/game/scenes/table/table.tscn").instantiate()
	tree.root.add_child(table)
	table.initialize(table._default_data())
	var data: Dictionary = table.demo_view.data.duplicate(true)
	data.merge({"kind": "lesson", "story": true, "variant": "", "hand": [12, 48]}, true)
	table._apply(data, [])
	expect(table._can_check() and not table._can_select(), "first check only")
	data.variant = "transfer"
	data.deal.claim = 12
	table._apply(data, [])
	expect(not table._can_check() and table._can_select(), "only a transfer now")
	for face: CardFace in table.hand.fan.get_children():
		expect_eq(face.disabled, face.card != 48, "only the ace is active")
	data.variant = "bluff"
	data.hand = [0, 1, 20, 45]
	data.storyCards = [20.0, 45.0]
	table._apply(data, [])
	expect(not table._can_check(), "stick to the bluff")
	for face: CardFace in table.hand.fan.get_children():
		expect_eq(face.disabled, face.card < 2, "keep both twos and enable the rest")
		if face.card >= 2:
			face.button_pressed = true
	expect(table.transfer_button.visible, "all bluff cards selected")
	data.variant = "final"
	data.hand = [0, 1]
	data.storyCards = [0.0, 1.0]
	data.deal.phase = "open"
	table._apply(data, [])
	expect(table.picker.visible and not table.lesson_dialog.visible, "opening on the same table")
	data.phase = "finished"
	data.deal.phase = "done"
	table._apply(data, [])
	expect(table.story_end.visible and not table.lesson_dialog.visible, "no result modal")
	var exits: Array = []
	table.match_events.ev_leave.connect(func(window: String) -> void: exits.append(window))
	table.story_end.get_node("Play").pressed.emit()
	expect_eq(exits, ["lesson_quick"], "start a real game")
	table.deinit()
	table.queue_free()
	await tree.process_frame


func test_practice_lets_the_player_open_and_reports_from_their_side() -> void:
	var table: Node = load("res://src/game/scenes/table/table.tscn").instantiate()
	tree.root.add_child(table)
	table.initialize(table._default_data())
	var view := TableView.new()
	view.set_view({"kind": "lesson", "variant": "own", "phase": "playing", "me": 0, "seats": [{"name": "Я"}, {"name": "Ира"}],
		"deal": {"phase": "open", "actor": 0}})
	expect(view.is_practice() and not view.is_check_lesson(), "variant own is the practice")
	expect_eq(table._label_for(view), "Правда или блеф?", "the plate teaches the choice")
	var plain := TableView.new()
	plain.set_view({"kind": "lesson", "phase": "playing", "me": 0, "deal": {"phase": "open", "actor": 0}})
	expect(plain.is_check_lesson() and not plain.is_practice(), "the first lesson stays check-only")
	expect_eq(table.lesson_recipient(view, {"loser": 0}), "Стопка твоя", "caught bluff")
	expect(table.lesson_recipient(view, {"loser": 1}).contains("Ира"), "checker takes the pile")
	var asked: Array = []
	table.match_events.ev_practice.connect(func(variant: String) -> void: asked.append(variant))
	table.lesson_dialog.primary_button.pressed.emit()
	expect_eq(asked.size(), 1, "«Мой ход» asks the match context for the practice")
	var next: Dictionary = table._view.data.duplicate(true)
	next["kind"] = "lesson"
	next["variant"] = "own"
	next["phase"] = "playing"
	table._lesson_shown = true
	table.lesson_dialog.open_dialog("Результат", "", "В клуб", "Мой ход")
	table._apply(next, [])
	expect(not table.lesson_dialog.visible and not table._lesson_shown, "same table clears the first result")
	next["phase"] = "finished"
	next["history"] = [{"t": "reveal", "truth": false, "seat": 1, "card": 21, "loser": 0}]
	table._apply(next, [])
	expect(table.lesson_dialog.visible and table.lesson_dialog.secondary_button.visible, "practice offers transfer")
	expect_eq(table.lesson_dialog.content.get_node("Recap/Fan/Card0").card, 21, "recap shows the actual revealed card")
	table.lesson_dialog.primary_button.pressed.emit()
	expect_eq(asked, ["own", "transfer"], "lessons follow the selected order")
	next["variant"] = "transfer"
	next["phase"] = "playing"
	next["deal"]["phase"] = "reply"
	next["deal"]["actor"] = 0
	next["me"] = 0
	table._apply(next, [])
	expect_eq(table._label_for(table._view), "Выбери туза", "transfer teaches selection")
	expect(not table._can_check() and table._can_select(), "transfer only")
	next["phase"] = "finished"
	table._apply(next, [])
	expect(table.lesson_dialog.visible and table.lesson_dialog.secondary_button.visible, "transfer offers a choice")
	var exits: Array = []
	table.match_events.ev_leave.connect(func(window: String) -> void: exits.append(window))
	table.lesson_dialog.primary_button.pressed.emit()
	table.lesson_dialog.secondary_button.pressed.emit()
	expect_eq(exits, ["lesson_quick", ""], "quick play and ordinary exit are distinct")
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
