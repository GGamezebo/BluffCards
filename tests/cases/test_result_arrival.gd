extends TestCase


func test_shared_result_and_refresh() -> void:
	var viewport := SubViewport.new()
	viewport.size = Vector2i(720, 1280)
	tree.root.add_child(viewport)
	var scene: Node = load("res://src/game/scenes/result/result.tscn").instantiate()
	var data: Dictionary = scene.demo_view.data.duplicate(true)
	for i in [4, 5]:
		data.seats.append({"seat":i, "avatar":i, "name":"Александр %d" % i})
	data.result = {"place":1, "placements":[[0,1,2,3,4,5]], "coins":15, "final":true}
	scene.demo_view = TableView.new()
	scene.demo_view.data = data
	viewport.add_child(scene)
	var heard := []
	scene.sfx.ev_played.connect(func(cue: SfxCue, _step: int) -> void: heard.append(cue))
	scene.initialize(scene._default_data())
	await tree.create_timer(0.32).timeout
	expect(scene.halo.modulate.a > 0.4, "the winner's halo rises")
	var arrival: Tween = scene._arrival
	scene.match_events.ev_view.emit(data, [])
	expect(scene._arrival == arrival, "refresh keeps the original animation")
	await tree.create_timer(0.8).timeout
	expect_eq(heard.count(scene.win_cue), 1, "one victory sound")
	expect_eq(heard.count(scene.payout_cue), 1, "one payout")
	expect_eq(scene.winner_faces.get_child_count(), 1, "only my avatar in the header")
	expect_eq(scene.winner_names.text, "Общая победа", "shared title")
	expect_eq(scene.places_box.get_child_count(), 6, "one row per tied player")
	for row in scene.places_box.get_children():
		expect_eq(row.get_node("Body/Cells/Rank").text, "1", "all six winners share first place")
		expect(row.get_node("Body/Cells/Name").size.x > 0, "the name has room beside the rank")
		expect(row.get_node("Body/Cells/Name").get_line_count() >= 1, "long names remain visible")
	expect(scene.places_box.size.x <= 664.0, "no horizontal overflow")
	expect(not scene.again_button.disabled and not scene.home_button.disabled, "actions available")
	var scroll := scene.get_node("Column/Frame/Paper/Scroll") as ScrollContainer
	expect(scroll.get_global_rect().encloses(scene.places_box.get_global_rect()), "all shared places fit")
	data.result.placements = [[3], [0], [1], [2], [4], [5]]
	data.result.place = 2
	scene.table_view.set_view(data)
	scene.match_events.ev_view.emit(data, [])
	for height in [1280, 1558, 1280]:
		viewport.size = Vector2i(720, height)
		for i in 10:
			await tree.process_frame
		expect(scroll.get_global_rect().encloses(scene.places_box.get_global_rect()), "all six rows fit after resizing")
		expect(scene.winner_faces.get_parent().vertical == (height == 1558), "winner layout follows height")
	scene.deinit()
	viewport.queue_free()
	await tree.process_frame


func test_standings_follow_seats_and_respect_survives_refresh() -> void:
	var scene: Node = load("res://src/game/scenes/result/result.tscn").instantiate()
	scene.match_events = MatchEvents.new()
	scene.table_view = TableView.new()
	tree.root.add_child(scene)
	scene.initialize(scene._default_data())
	var intents := []
	scene.match_events.ev_intent.connect(func(op: int, payload: Dictionary) -> void:
		intents.append([op, payload.seat]))
	var rows := scene.places_box as VBoxContainer
	var first := rows.get_child(0).get_node("Body/Cells")
	var mine := rows.get_child(1).get_node("Body/Cells")
	expect_eq(first.get_node("Minus").text, "−1", "the winner's penalties follow seat 3")
	expect_eq(first.get_node("Prize").text, "+30", "the server prize follows seat 3")
	expect_eq(mine.get_node("Prize").text, "+15", "my prize")
	expect(not mine.get_node("Respect/Button").visible, "no self vote")
	var button := first.get_node("Respect/Button") as Button
	button.pressed.emit()
	button.pressed.emit()
	expect_eq(intents, [[MatchOps.RESPECT, 3]], "respect goes to the right seat once")
	var data: Dictionary = scene.table_view.data
	data.result.placements = [[3, 1], [0], [2]]
	data.result.prizes["3"] = 165000
	data.seats[3].name = "ДлинноеИмяБезПробелов"
	scene.match_events.ev_view.emit(data, [])
	for i in 4:
		await tree.process_frame
	first = rows.get_child(0).get_node("Body/Cells")
	expect(first.get_node("Respect/Button").disabled, "refresh remembers respect")
	expect_eq(rows.get_child(2).get_node("Body/Cells/Rank").text, "3", "two winners occupy two places")
	expect_eq(first.get_node("Prize").text, "+165 000", "high payout fits the prize format")
	expect(first.get_node("Name").get_line_count() > 1, "unbroken names wrap")
	data.kind = "friends"
	data.mode = "series"
	data.me = -1
	scene.match_events.ev_view.emit(data, [])
	first = rows.get_child(0).get_node("Body/Cells")
	expect(not first.get_node("Prize").visible and not scene.coins_line.visible, "friends play without prizes")
	expect(not first.get_node("Minus").visible, "no misleading last-deal penalties in a series")
	expect(not first.get_node("Respect").visible, "no spectator voting")
	scene.deinit()
	scene.queue_free()
	await tree.process_frame


func test_personal_stats_are_private_optional_and_independent_of_moment() -> void:
	var scene: Node = load("res://src/game/scenes/result/result.tscn").instantiate()
	var data: Dictionary = scene.demo_view.data.duplicate(true)
	data.result.erase("moment")
	scene.demo_view = TableView.new()
	scene.demo_view.data = data
	scene.table_view = TableView.new()
	scene.match_events = MatchEvents.new()
	tree.root.add_child(scene)
	scene.initialize(scene._default_data())
	await tree.process_frame
	var rows: VBoxContainer = scene.places_box
	var strip: Node = scene.personal_stats
	expect(strip.visible and not scene.moment_block.visible, "personal stats without a shared moment")
	expect(not rows.get_child(0).has_node("Body/PersonalStats"), "not on winner row")
	expect_eq(strip.counters.map(func(b: Button) -> String: return b.get_node("Pair/Count").text), ["7", "4", "18"], "demo counters")
	expect_eq(strip.counters.map(func(b: Button) -> bool: return b.get_node("Divider").visible), [false, true, true], "lines only between counters")
	strip.counters[0].grab_focus()
	await tree.process_frame
	expect(strip.hint.visible and not strip.hint.text.is_empty(), "keyboard focus explains the icon")
	var first_hint: String = strip.hint.text
	var before := rows.get_global_rect()
	strip.counters[2].pressed.emit()
	await tree.process_frame
	await tree.process_frame
	expect_eq(rows.get_global_rect(), before, "a stat bubble never moves the standings")
	expect(strip.hint.visible and strip.hint.text != first_hint, "tap explains another counter")
	expect(not scene.again_button.disabled, "no modal")
	for stats in [{"catches": 123, "maxPile": 0}, {"catches": 0}, {}]:
		data.result.personalStats = stats
		scene.table_view.set_view(data)
		scene.match_events.ev_view.emit(data, [])
		await tree.process_frame
		strip = scene.personal_stats
		expect_eq(rows.get_child_count(), 4, "refresh keeps one row per seat")
		expect_eq(strip.visible, stats.get("catches", 0) > 0, "hide zero totals")
		if strip.visible:
			expect(not strip.counters[0].visible and strip.counters[1].visible and not strip.counters[2].visible, "only catches")
			expect_eq(strip.get_node("Strip/Catch/Pair/Count").text, "123", "three digits")
			expect(not strip.get_node("Strip/Catch/Divider").visible, "no line beside a lonely counter")
	scene.deinit()
	scene.queue_free()
	await tree.process_frame
