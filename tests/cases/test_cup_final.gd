extends TestCase

## The final of a tournament looks like a table of four: three big opponents in the places of a quick game,
## the two eliminated players small on the cloth; whoever surrenders in the final keeps the seat.


func test_final_is_a_table_of_four() -> void:
	var scene := await _open(_view(4, {"mode": "quick"}))
	var four := _row(scene)
	await _close(scene)
	scene = await _open(_final([2, 4]))
	expect_eq(scene._seat_nodes.keys(), [1, 3, 5], "only the finalists have seats")
	expect_eq(_row(scene), four, "the same places and sizes as at a table of four")
	expect(scene.title_label.text.ends_with("4 игрока"), "the title counts the finalists")
	expect_eq(scene.bench.get_child_count(), 2, "two small portraits")
	for seat: int in [2, 4]:
		var face: Rect2 = scene._reaction_body(seat)
		expect(face.has_area() and face.size.x < four[0].size.x * 0.5, "seat %d is a small portrait" % seat)
		for node: TableSeat in scene._seat_nodes.values():
			expect(not node.get_global_rect().intersects(face), "the bench is clear of the seats")
	scene._show_bubble(2, "Привет", null)
	expect(scene.reaction_fx.bubble.visible, "a word of an eliminated player is heard")
	await _expect_tap(scene)
	await _close(scene)


func test_big_packets_keep_clear_of_the_bench() -> void:
	for packet: int in [6, 13, 24, 30]:
		var view := _final([2, 4])
		view["deal"].merge({"packet": packet, "pile": packet, "packets": [packet]}, true)
		var scene := await _open(view)
		for card: Control in scene.trick.backs.get_children():
			for seat: int in [2, 4]:
				expect(not card.get_global_rect().intersects(scene.bench.face_rect(seat)), "packet %d is clear of the bench" % packet)
		await _close(scene)


func test_bench_on_a_wide_screen() -> void:
	var size := tree.root.size
	tree.root.size = Vector2i(1280, 800)
	for out: Array in [[2, 4], [0, 4]]:
		var scene := await _open(_final(out))
		scene.watch_dialog.hide()
		var bench: Rect2 = scene.bench.get_global_rect()
		expect(scene.get_global_rect().encloses(bench), "on screen")
		for part: Control in [scene.menu_button, scene.side_right, scene.trick] + scene._seat_nodes.values():
			expect(not part.get_global_rect().intersects(bench), "%s: clear of %s" % [out, part.name])
		await _expect_tap(scene)
		await _close(scene)
	tree.root.size = size


func test_the_deal_of_the_final_takes_the_losers_away() -> void:
	var scene := await _open(_view(6, {"mode": "series", "deal_no": 1}))
	expect_eq([scene._seat_nodes.size(), scene.bench.visible], [5, false], "six play the first deal")
	scene.match_events.ev_view.emit(_final([2, 4]), [{"t": "deal", "seat": -1, "count": 2}, {"t": "draw", "seat": 1, "count": 1}])
	expect_eq([scene._seat_nodes.keys(), scene.bench.visible], [[1, 3, 5], true], "seated before the first card")
	await _close(scene)


func test_surrender_in_the_final_keeps_the_seat() -> void:
	var view := _final([2, 4])
	var scene := await _open(view)
	view = view.duplicate(true)
	view["seats"][3].merge({"alive": false, "cards": 0, "minus": []}, true)
	scene.match_events.ev_view.emit(view, [])
	await tree.process_frame
	expect_eq([scene._seat_nodes.keys(), scene.bench.get_child_count()], [[1, 3, 5], 2], "the seat stays")
	await _close(scene)


func test_eliminated_player_watches_four() -> void:
	var view := _final([0, 4])
	view["hand"] = []
	var scene := await _open(view)
	expect_eq(scene._seat_nodes.keys(), [1, 2, 3, 5], "all four finalists")
	expect_eq(scene.bench.get_child_count(), 1, "my own portrait is not on the bench")
	expect(scene.title_label.text.ends_with("4 игрока"), "the title")
	var row := _row(scene)
	for i in row.size():
		expect(scene.get_global_rect().encloses(row[i]), "seat %d is on screen" % i)
		if i > 0:
			expect(row[i].position.x >= row[i - 1].end.x, "seat %d is clear of its neighbour" % i)
	await _close(scene)


func test_friends_series_keeps_its_row() -> void:
	var view := _final([2, 4])
	view["kind"] = "friends"
	var scene := await _open(view)
	expect_eq([scene._seat_nodes.size(), scene.bench.visible], [5, false], "only tournaments have a final of four")
	await _close(scene)


func _expect_tap(scene: Node) -> void:
	var at: Vector2 = scene.get_viewport().get_screen_transform() * scene.bench.get_child(0).get_global_rect().get_center()
	for down in [true, false]:
		var event := InputEventMouseButton.new()
		event.button_index = MOUSE_BUTTON_LEFT
		event.pressed = down
		event.position = at
		event.global_position = at
		tree.root.push_input(event)
		await tree.process_frame
	expect(scene.club_card.visible, "a tap on a small portrait opens the card")


func _row(scene: Node) -> Array[Rect2]:
	var out: Array[Rect2] = []
	for node: TableSeat in scene._seat_nodes.values():
		out.append(node.get_global_rect())
	return out


func _final(out: Array) -> Dictionary:
	var view := _view(6, {"mode": "series", "deal_no": 2})
	for seat: int in out:
		view["seats"][seat].merge({"alive": false, "cards": 0, "minus": [], "out": false}, true)
	return view


func _view(count: int, game: Dictionary) -> Dictionary:
	var view: Dictionary = (load("res://src/game/scenes/table/demo_view.tres") as TableView).data.duplicate(true)
	while view["seats"].size() < count:
		var seat: Dictionary = view["seats"][1].duplicate(true)
		seat.merge({"seat": view["seats"].size(), "id": "extra%d" % view["seats"].size()}, true)
		view["seats"].append(seat)
	view.merge({"kind": "public", "fee": 0}, true)
	view.merge(game, true)
	return view


func _open(view: Dictionary) -> Node:
	var scene: Node = load("res://src/game/scenes/table/table.tscn").instantiate()
	scene.demo_view = TableView.new()
	scene.demo_view.data = view.duplicate(true)
	tree.root.add_child(scene)
	scene.initialize(scene._default_data())
	for i in 6:
		await tree.process_frame
	return scene


func _close(scene: Node) -> void:
	scene.deinit()
	scene.queue_free()
	await tree.process_frame
