extends TestCase

## Help of the first two real games: who gets it, the clouds with their flares, how many times, Masha's
## plates in the very first game, and the clock that runs on behind them.

const USUAL := 0.34


func _data(completed: Variant, kind: String = "public", mode: String = "quick", me: int = 0) -> Dictionary:
	var data := {"kind": kind, "mode": mode, "me": me}
	if completed != null:
		data["completed_games"] = completed
	return data


func _open(completed: int, change: Dictionary = {}) -> Node:
	var viewport := SubViewport.new()
	viewport.size = Vector2i(720, 1560)
	tree.root.add_child(viewport)
	var table: Node = load("res://src/game/scenes/table/table.tscn").instantiate()
	var data: Dictionary = table.demo_view.data.duplicate(true)
	data["completed_games"] = completed
	(data["deal"] as Dictionary).merge(change, true)
	table.demo_view = TableView.new()
	table.demo_view.data = data
	table.table_view.entrance_events = []
	viewport.add_child(table)
	table.initialize(table._default_data())
	await tree.process_frame
	return table


func _close(table: Node) -> void:
	table.deinit()
	table.get_parent().queue_free()
	await tree.process_frame


## The same view in a later round of the game: a new turn of the player.
func _next_turn(table: Node, round_no: int) -> void:
	var data: Dictionary = table._view.data.duplicate(true)
	data["deal"]["round"] = round_no
	table._apply(data)


func _shown(table: Node) -> Array:
	return table.first_games.clouds.filter(func(cloud: HintCloud) -> bool: return cloud.modulate.a > 0.5) \
		.map(func(cloud: HintCloud) -> String: return cloud.label.text)


func _until(done: Callable, limit: float = 8.0) -> bool:
	var waited := 0.0
	while not done.call() and waited < limit:
		await tree.process_frame
		waited += tree.root.get_process_delta_time()
	return done.call()


const OPENING := {"phase": "open", "opener": 0, "actor": 0, "pile": 0, "packet": 0, "packets": [], "claim": -1}


func test_only_first_two_public_quick_games() -> void:
	expect_eq(FirstGames.games_done(_data(0)), 0, "the first game")
	expect_eq(FirstGames.games_done(_data(1)), 1, "the second game")
	expect_eq(FirstGames.games_done(_data(7)), FirstGames.GAMES, "a veteran")
	expect_eq(FirstGames.games_done(_data(null)), FirstGames.GAMES, "an unknown count")
	expect_eq(FirstGames.games_done(_data(0, "public", "series")), FirstGames.GAMES, "a tournament")
	expect_eq(FirstGames.games_done(_data(0, "friends")), FirstGames.GAMES, "a friends room")
	expect_eq(FirstGames.games_done(_data(0, "lesson")), FirstGames.GAMES, "the mission")
	expect_eq(FirstGames.games_done(_data(0, "public", "quick", -1)), FirstGames.GAMES, "a watcher")


func test_reply_flares_the_packet_then_the_hand() -> void:
	for completed: int in [0, 1]:
		var table := await _open(completed)
		var help: FirstGames = table.first_games
		var packet: float = table.trick.check_light.target
		expect(is_equal_approx(packet, USUAL), "the usual light before the first cloud")
		await _until(func() -> bool: return help.light() == FirstGames.PACKET)
		await tree.create_timer(0.3).timeout
		expect_eq(_shown(table), ["Проверь карту"], "game %d: the first cloud" % (completed + 1))
		expect_eq([table.trick.check_light.target, table.hand_turn_light.target], [table.hint_flare, USUAL], "the packet flares, the hand does not")
		expect(table._can_check() and table._can_select(), "both moves are open")
		await _until(func() -> bool: return help.light() == FirstGames.HAND)
		await tree.create_timer(0.3).timeout
		expect_eq(_shown(table), ["Проверь карту", "или переведи"], "both clouds make one phrase")
		expect_eq([table.trick.check_light.target, table.hand_turn_light.target], [USUAL, table.hint_flare], "now the hand flares")
		await _until(func() -> bool: return help.light().is_empty())
		expect_eq([table.trick.check_light.target, table.hand_turn_light.target], [USUAL, USUAL], "then both are normal")
		expect(await _until(func() -> bool: return _shown(table).is_empty()), "and the clouds leave")
		await _close(table)


func test_opening_goes_on_with_the_player() -> void:
	var table := await _open(0, OPENING)
	var help: FirstGames = table.first_games
	await _until(func() -> bool: return help.light() == FirstGames.HAND)
	expect_eq(table.hand_turn_light.target, table.hint_flare, "the hand flares first")
	table._selected.assign([table._view.hand()[0]])
	table._render_controls()
	expect_eq(help.light(), FirstGames.PICKER, "chosen cards bring the next cloud at once")
	expect_eq(help.clouds[1].label.text, "и назови. Можно соврать!", "about their name")
	expect_eq(table.trick.check_light.target, table.hint_flare, "the ranks flare")
	table._claim = 5
	table._render_controls()
	expect(help.light().is_empty(), "a named rank ends the hint")
	expect(table.declare_button.visible, "the move is ready")
	await tree.create_timer(0.3).timeout
	expect_eq(_shown(table), [], "no cloud is left")
	await _close(table)


func test_a_move_sends_the_clouds_away() -> void:
	var table := await _open(0)
	var help: FirstGames = table.first_games
	await _until(func() -> bool: return help.light() == FirstGames.PACKET)
	for part: Control in [help, help.clouds[0], help.clouds[1]]:
		expect_eq(part.mouse_filter, Control.MOUSE_FILTER_IGNORE, "%s lets taps through" % part.name)
	table._selected.assign([table._view.hand()[0]])
	table._render_controls()
	expect(help.light().is_empty(), "chosen cards end the hint")
	table._selected.clear()
	table._render_controls()
	await tree.create_timer(0.5).timeout
	expect(help.light().is_empty(), "it does not come back in the same turn")
	await _close(table)


func test_mandatory_check_has_one_cloud() -> void:
	var table := await _open(0, {"mandatory": true})
	await _until(func() -> bool: return table.first_games.light() == FirstGames.PACKET)
	await tree.create_timer(0.3).timeout
	expect_eq(_shown(table), ["Проверь карту!"], "nothing to transfer")
	await _until(func() -> bool: return table.first_games.light().is_empty())
	expect_eq(table.hand_turn_light.target, 0.0, "the hand stays dark")
	await _close(table)


func test_three_times_per_game_then_silence() -> void:
	var table := await _open(1)
	var help: FirstGames = table.first_games
	for turn in 5:
		_next_turn(table, 10 + turn)
		var came := await _until(func() -> bool: return not help.light().is_empty(), 0.6)
		expect_eq(came, turn < help.shows_per_game, "reply %d" % (turn + 1))
	var opening: Dictionary = table._view.data.duplicate(true)
	opening["deal"].merge(OPENING, true)
	table._apply(opening)
	expect(await _until(func() -> bool: return not help.light().is_empty(), 0.6), "an opening has a count of its own")
	await _close(table)


func test_veterans_see_a_clean_table() -> void:
	var table := await _open(2)
	await tree.create_timer(0.6).timeout
	expect(table.first_games.light().is_empty() and _shown(table).is_empty(), "no clouds from the third game on")
	table.first_games.tell_time(20)
	table.first_games.tell_four(9, true)
	expect(not table.first_games.is_talking(), "and no Masha")
	expect_eq(table.title_label.text, "Быстрая игра - 4 игрока", "the plate says the table's name")
	await _close(table)


func test_title_never_turns_into_a_hint() -> void:
	var table := await _open(0)
	expect_eq(table.title_label.text, "Быстрая игра - 4 игрока", "also in the first game")
	await _close(table)


func test_masha_tells_the_time_over_the_first_deal() -> void:
	for completed: int in [0, 1]:
		var table: Node = load("res://src/game/scenes/table/table.tscn").instantiate()
		var data: Dictionary = table.demo_view.data.duplicate(true)
		data["completed_games"] = completed
		data["timer"] = 15
		table.demo_view = TableView.new()
		table.demo_view.data = data
		table.table_view.entrance_events = [{"t": "deal", "seat": -1, "count": 1}, {"t": "draw", "seat": 1, "count": 3}, {"t": "turn", "seat": -1, "to": 0}]
		tree.root.add_child(table)
		table.initialize(table._default_data())
		expect_eq(table.first_games.is_talking(), completed == 0, "Masha comes only in the first game")
		if completed == 0:
			await _until(table.first_games.plate.is_open)
			expect_eq(table.first_games.plate.title_label.text, "15 секунд на ход!", "the number comes from the server")
			expect(not table._my_turn(), "no move under the plate")
			await _until(func() -> bool: return not table._busy, 12.0)
			expect(not table.first_games.is_talking(), "the plate is gone before the move")
			await _until(func() -> bool: return not table.first_games.light().is_empty())
			expect(not table.first_games.light().is_empty(), "then the hint comes")
		table.deinit()
		table.queue_free()
		await tree.process_frame


func test_masha_tells_a_four_once_and_the_clock_runs_on() -> void:
	var table := await _open(0)
	var plate: ComicPlate = table.first_games.plate
	var titles: Array[String] = []
	plate.ev_shown.connect(func() -> void: titles.append(plate.title_label.text))
	var next: Dictionary = table._view.data.duplicate(true)
	next["deal"].merge(OPENING, true)
	next["deal"].merge({"actor": 1, "turn_left": 20.0, "turn_total": 20.0}, true)
	table.match_events.ev_view.emit(next, [{"t": "four", "seat": 2, "rank": 9}])
	await _until(plate.is_open, 12.0)
	expect(plate.is_open(), "somebody's four")
	expect_eq(plate.cards_box.get_child_count(), 4, "with its cards")
	# The next player moves on the server while the plate is up.
	var later := next.duplicate(true)
	later["deal"].merge({"actor": 0, "round": 9}, true)
	table.match_events.ev_view.emit(later, [{"t": "turn", "seat": 1, "to": 0}])
	await _until(func() -> bool: return not table._busy, 12.0)
	expect(table._turn_left < 18.5 and table._turn_left > 10.0, "the shown clock counts the plate too (%.1f)" % table._turn_left)
	table.match_events.ev_view.emit(later, [{"t": "four", "seat": 1, "rank": 8}])
	await _until(func() -> bool: return not table._busy, 12.0)
	expect_eq(titles, [table.first_games.their_four_plate.title] as Array[String], "somebody's four is told once")
	table.match_events.ev_view.emit(later, [{"t": "four", "seat": 0, "rank": 7}])
	await _until(func() -> bool: return not table._busy, 12.0)
	expect_eq(titles.back(), table.first_games.own_four_plate.title, "the player's own four has a plate of its own")
	await _close(table)


func test_no_plate_over_the_end_of_the_game() -> void:
	var table := await _open(0)
	var over: Dictionary = table._view.data.duplicate(true)
	over["phase"] = "finished"
	table.match_events.ev_view.emit(over, [{"t": "four", "seat": 2, "rank": 9}])
	await _until(func() -> bool: return not table._busy, 12.0)
	expect(not table.first_games.is_talking(), "the result comes at once")
	await _close(table)


func test_clouds_stay_on_screen_and_off_the_cards() -> void:
	for dimensions: Vector2i in [Vector2i(720, 1560), Vector2i(960, 1280), Vector2i(2048, 1280)]:
		for change: Dictionary in [{}, OPENING]:
			var table := await _open(0, change)
			var viewport := table.get_parent() as SubViewport
			viewport.size = dimensions
			await tree.create_timer(0.3).timeout
			await _until(func() -> bool: return _shown(table).size() == 2)
			await tree.create_timer(0.35).timeout
			var screen := Rect2(Vector2.ZERO, dimensions)
			var boxes: Array = table.first_games.clouds.map(func(cloud: HintCloud) -> Rect2: return cloud.get_global_rect())
			expect(not boxes[0].intersects(boxes[1]), "%s: the clouds do not overlap" % dimensions)
			for box: Rect2 in boxes:
				expect(screen.encloses(box), "%s: a cloud is whole on screen %s" % [dimensions, box])
			await _close(table)
