extends TestCase

## «Реванш» on the client: the dock in every state, votes, ways out of a vote and the move to the new table.

const GAME := "g1"
var _votes: Array = []
var _searches: int = 0
var _leaves: int = 0
var _toasts: Array = []


func _open(size := Vector2i(720, 1280), rematch: Variant = null) -> Node:
	_votes = []
	_searches = 0
	_leaves = 0
	_toasts = []
	var viewport := SubViewport.new()
	viewport.size = size
	tree.root.add_child(viewport)
	var scene: Node = load("res://src/game/scenes/result/result.tscn").instantiate()
	var data: Dictionary = scene.demo_view.data.duplicate(true)
	data["game"] = GAME
	data["rematch"] = {"game": GAME, "state": "offer"} if rematch == null else rematch
	scene.demo_view = TableView.new()
	scene.demo_view.data = data
	scene.table_view = TableView.new()
	scene.match_events = MatchEvents.new()
	scene.online_events = OnlineEvents.new()
	scene.match_events.ev_intent.connect(func(op: int, p: Dictionary) -> void:
		if op == MatchOps.REMATCH:
			_votes.append(p["on"])
			expect_eq(p["game"], GAME, "a vote names its game"))
	scene.match_events.ev_leave.connect(func(_w: String) -> void: _leaves += 1)
	scene.online_events.ev_find_table.connect(func(_m: String, _s: int, _f: int) -> void: _searches += 1)
	scene.online_events.ev_toast.connect(func(text: String) -> void: _toasts.append(text))
	viewport.add_child(scene)
	scene.initialize(scene._default_data())
	await _frames()
	return scene


func _frames() -> void:
	for i in 4:
		await tree.process_frame


func _say(scene: Node, data: Dictionary) -> void:
	scene.table_view.data["rematch"] = data.merged({"game": GAME})
	scene.match_events.ev_rematch.emit()
	await _frames()


func _drop(scene: Node) -> void:
	var viewport := scene.get_parent()
	scene.deinit()
	viewport.queue_free()
	await tree.process_frame


static func open(seats: Array, voted: bool, left := 12.0) -> Dictionary:
	return {"state": "open", "seats": seats, "voted": voted, "left": left, "total": 15}


func test_dock_never_moves_and_keeps_its_words_whole() -> void:
	for size: Vector2i in [Vector2i(720, 1278), Vector2i(720, 1558), Vector2i(2048, 1280)]:
		var scene := await _open(size)
		var home: Rect2 = scene.home_button.get_global_rect()
		var dock: Rect2 = scene.get_node("Column/Frame/ActionDock").get_global_rect()
		var rows: Array = scene.places_box.get_children()
		for state: Dictionary in [{"state": "offer"}, open([3], false), open([3, 0], true), open([1, 2, 3, 0], true), open([3], false), {"state": "closed"}, {"state": "none"}]:
			await _say(scene, state)
			var label := "%s %s" % [size, state]
			expect_eq(scene.home_button.get_global_rect(), home, "home stays: " + label)
			expect_eq(scene.get_node("Column/Frame/ActionDock").get_global_rect(), dock, "the dock stays: " + label)
			for button: Button in [scene.again_button, scene.rematch.call_button, scene.rematch.cancel_button]:
				if button.is_visible_in_tree():
					expect(button.size.x >= button.get_minimum_size().x and button.size.x >= 100.0 and button.size.y >= 88.0, "room for %s: %s" % [button.name, label])
			for row: Control in [scene.rematch.call_row, scene.rematch.wait_panel]:
				if row.is_visible_in_tree():
					expect(row.get_combined_minimum_size().x <= row.size.x, "faces and seconds fit: " + label)
		expect_eq(scene.places_box.get_children(), rows, "votes rebuild no row")
		await _drop(scene)


func test_states_and_sounds() -> void:
	var scene := await _open()
	var heard := []
	scene.sfx.ev_played.connect(func(cue: SfxCue, _step: int) -> void: heard.append(cue))
	var bar: RematchBar = scene.rematch
	expect(bar.visible and bar.call_button.visible and not bar.call_face.visible, "the offer has no faces")
	expect_eq([scene.again_button.text, scene.again_button.theme_type_variation], ["Новый стол", &"NoirLineButton"], "the search steps aside")
	await _say(scene, open([3], false))
	expect(bar.call_face.visible and bar.call_seconds.visible, "a call shows its first face and the time")
	expect_eq(bar.call_face.avatar_id, 1, "the face of seat 3")
	expect_eq(bar.call_seconds.text, "12 с", "seconds")
	await _say(scene, open([3, 1], false, 9.0))
	expect_eq(heard.count(scene.call_cue), 1, "one quiet click per game")
	await _say(scene, open([3, 1, 2, 0], true, 9.0))
	expect(not scene.again_button.visible and bar.cancel_button.visible, "waiting: only a cancel")
	expect_eq(bar.faces.map(func(f: Avatar) -> int: return f.avatar_id), [4, 1, 0], "the own face first")
	expect(bar.more.visible and bar.more.text == "+1", "the rest as a number")
	await _say(scene, {"state": "closed", "missed": true})
	await _say(scene, {"state": "closed", "missed": true})
	expect_eq(_toasts, ["Реванш не собрался"], "said once")
	expect(not bar.visible and scene.again_button.visible, "the usual screen")
	expect_eq([scene.again_button.text, scene.again_button.theme_type_variation], ["Ещё раз", &"NoirGoldButton"], "the usual button")
	expect_eq(heard.count(scene.win_cue) + heard.count(scene.lose_cue), 0, "the outcome is not played again")
	await _drop(scene)
	for data: Dictionary in [{}, {"state": "offer", "game": "older"}]:
		scene = await _open(Vector2i(720, 1280), data)
		expect(not scene.rematch.visible and scene.again_button.text == "Ещё раз", "older server or another game: the old screen")
		await _drop(scene)


func test_double_taps_answers_and_a_lost_answer() -> void:
	var scene := await _open()
	var bar: RematchBar = scene.rematch
	bar.answer_sec = 0.15
	bar.call_button.pressed.emit()
	bar.call_button.pressed.emit()
	expect_eq(_votes, [true], "one vote per tap until the answer")
	await _say(scene, open([3], false))
	bar.call_button.pressed.emit()
	expect_eq(_votes, [true], "a foreign vote is no answer")
	await _say(scene, open([3, 0], true))
	bar.cancel_button.pressed.emit()
	bar.cancel_button.pressed.emit()
	expect_eq(_votes, [true, false], "one cancel")
	await _say(scene, open([3], false).merged({"ack": bar.request_id}))
	bar.call_button.pressed.emit()
	await tree.create_timer(0.3).timeout
	bar.call_button.pressed.emit()
	expect_eq(_votes, [true, false, true, true], "no answer: free again")
	scene.match_events.ev_error.emit("rematch_closed")
	expect(not bar.visible and not scene.again_button.disabled and scene.again_button.visible, "refused: the usual way is open")
	await _say(scene, open([3], false, 0.0))
	bar.grace_sec = 0.0
	await tree.create_timer(0.1).timeout
	expect(not bar.visible and scene.again_button.text == "Ещё раз", "the server is silent after the end: no eternal wait")
	await _drop(scene)


func test_ways_out_take_the_vote_back_first() -> void:
	for way: String in ["home", "contracts"]:
		var go := func(scene: Node) -> void:
			if way == "home":
				scene.home_button.pressed.emit()
			else:
				scene.on_event("ev.close_contracts", {"play": true})
		var gone := func() -> int: return _leaves + _searches
		var scene := await _open()
		go.call(scene)
		expect_eq([gone.call(), _votes], [1, []], way + ": nothing to take back")
		await _drop(scene)

		scene = await _open(Vector2i(720, 1280), open([0, 3], true).merged({"game": GAME}))
		go.call(scene)
		expect_eq([gone.call(), _votes], [0, [false]], way + ": the cancel goes first")
		await _say(scene, open([3], false))
		expect_eq(gone.call(), 0, way + ": unrelated update")
		await _say(scene, open([3], false).merged({"ack": scene.rematch.request_id - 1}))
		expect_eq(gone.call(), 0, way + ": stale answer")
		await _say(scene, open([3], false).merged({"ack": scene.rematch.request_id}))
		expect_eq(gone.call(), 1, way + ": out after the answer")
		await _drop(scene)

		scene = await _open(Vector2i(720, 1280), open([0, 3], true).merged({"game": GAME}))
		go.call(scene)
		await _say(scene, {"state": "started", "seats": [0, 3], "voted": true, "match": "m2"})
		scene.on_event("ev.close_contracts", {"play": true})
		expect_eq([gone.call(), _searches], [0, 0], way + ": the game has started, no second search")
		await _drop(scene)

		scene = await _open(Vector2i(720, 1280), open([0, 3], true).merged({"game": GAME}))
		scene.rematch.answer_sec = 0.1
		go.call(scene)
		await tree.create_timer(0.25).timeout
		expect_eq([_leaves, _searches], [1, 0], way + ": timeout returns home")
		await _say(scene, open([3], false).merged({"ack": scene.rematch.request_id}))
		expect_eq(_searches, 0, way + ": late answer cannot start a search")
		await _drop(scene)

		scene = await _open(Vector2i(720, 1280), open([0, 3], true).merged({"game": GAME}))
		scene.match_events.ev_connection.emit(false)
		expect(not scene.rematch.visible and scene.again_button.visible, "no connection: the vote is gone")
		await _drop(scene)


func test_search_after_unconfirmed_vote() -> void:
	var scene := await _open()
	scene.rematch.answer_sec = 0.1
	scene.rematch.call_button.pressed.emit()
	await tree.create_timer(0.25).timeout
	scene.again_button.pressed.emit()
	expect_eq([_votes, _searches], [[true, false], 0], "a lost yes must be withdrawn before search")
	await _say(scene, open([3], false))
	expect_eq(_searches, 0, "another vote cannot authorize search")
	await _say(scene, {"state": "started", "seats": [0, 3], "voted": true, "match": "m2"})
	expect_eq([_leaves, _searches], [0, 0], "the committed rematch wins after a lost yes")
	await _drop(scene)


func test_no_vote_while_the_search_runs() -> void:
	var scene := await _open()
	scene.again_button.pressed.emit()
	expect(_searches == 1 and scene.rematch.call_button.disabled, "the search is chosen")
	await _say(scene, open([3], false))
	expect(scene.rematch.call_button.disabled, "a call does not open the button again")
	scene.online_events.ev_find_failed.emit()
	expect(not scene.rematch.call_button.disabled and not scene.again_button.disabled, "both are back after a failure")
	await _drop(scene)


func test_updates_keep_scroll_window_and_contracts() -> void:
	var scene := await _open()
	var scroll: ScrollContainer = scene.scroll
	scroll.get_child(0).custom_minimum_size.y = 3000.0
	await _frames()
	scroll.scroll_vertical = 300
	scene.reward_show.show_level(8)
	scene.on_event("ev.open_contracts", {})
	await _say(scene, open([3], false))
	await _say(scene, open([3, 0], true))
	await _say(scene, {"state": "closed"})
	expect_eq(scroll.scroll_vertical, 300, "the scroll stays")
	expect(scene.reward_show.is_open() and not scene.content.visible, "windows stay")
	expect_eq(_votes, [], "opening a window is no consent")
	await _drop(scene)


func test_touch_reaches_44_points_on_the_smallest_phone() -> void:
	var scene := await _open(Vector2i(720, 1278))
	await _say(scene, open([3, 0], true))
	var pt := 320.0 / 720.0
	for button: TouchButton in [scene.rematch.call_button, scene.rematch.cancel_button, scene.again_button, scene.home_button]:
		expect((button.size.y + button.reach.y + button.reach.w) * pt >= 44.0, "finger room of " + button.name)
		expect(button._has_point(Vector2(5, button.size.y - 1)) and not button._has_point(Vector2(5, -30)), "only near it")
	await _drop(scene)


func test_session_moves_once_and_keeps_the_result() -> void:
	var session: Node = load("res://src/game/scenes/match_session/match_session.tscn").instantiate()
	session.match_events = MatchEvents.new()
	session.online_events = OnlineEvents.new()
	session.table_view = TableView.new()
	var old := {"kind": "public", "phase": "finished", "me": 0, "game": GAME, "result": {"place": 1}}
	session.table_view.set_view(old.duplicate(true))
	tree.root.add_child(session)
	session.initialize({"match_id": "", "rematch": true})
	expect_eq(session.table_view.phase(), "finished", "the result stays while the new table waits")
	session._match_id = "m1"
	var opened := []
	var views := []
	session.online_events.ev_open_rematch.connect(func(id: String) -> void: opened.append(id))
	session.match_events.ev_view.connect(func(v: Dictionary, _e: Array) -> void: views.append(v))
	var send := func(op: int, data: Dictionary, id: String = "m1") -> void:
		var state := NakamaRTAPI.MatchData.new()
		state.match_id = id
		state.op_code = op
		state.data = JSON.stringify(data)
		session._on_match_state(state)
	var started := {"game": GAME, "state": "started", "voted": true, "seats": [0, 1], "match": "m2"}
	send.call(MatchOps.REMATCH_STATE, started.merged({"game": "older"}, true))
	send.call(MatchOps.REMATCH_STATE, started, "m0")
	expect_eq(opened, [], "a stale message moves nobody")
	send.call(MatchOps.REMATCH_STATE, {"game": GAME, "state": "closed"})
	expect_eq(opened, [], "nor does the end of a gathering")
	send.call(MatchOps.REMATCH_STATE, started)
	send.call(MatchOps.REMATCH_STATE, started)
	send.call(MatchOps.VIEW, {"view": old.merged({"rematch": started}), "events": []})
	expect_eq(opened, ["m2"], "one move, whatever repeats")
	views.clear()
	send.call(MatchOps.VIEW, {"view": {"kind": "public", "phase": "waiting", "reserved": true, "me": 0}, "events": []})
	expect_eq([views.size(), session.table_view.phase()], [0, "finished"], "a waiting new table shows nothing")
	send.call(MatchOps.VIEW, {"view": {"kind": "public", "phase": "playing", "me": 0, "game": "g2"}, "events": [{"t": "deal"}]})
	expect_eq([session._screen, session.table_view.entrance_events.size()], ["ev.open_table", 1], "the deal opens the table")
	session.deinit()
	session.queue_free()
	await tree.process_frame
