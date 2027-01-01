extends TestCase

## On a PC the cards of a short hand lie whole over the bottom bar; a phone keeps the bar of the scene.


func test_the_hand_lies_whole_over_the_bar_on_a_pc() -> void:
	for screen: Vector2i in [Vector2i(1707, 1280), Vector2i(2048, 1280), Vector2i(2276, 1280)]:
		for count: int in [1, 5, 7, 13]:
			var scene := await _open(screen, count)
			var bar := (scene.turn_plate as Control).get_global_rect().position.y
			var lowest := 0.0
			for card: Control in scene.hand.fan.get_children():
				lowest = maxf(lowest, (card.get_global_transform() * Rect2(Vector2.ZERO, card.size)).end.y)
			expect(lowest <= bar + 1.0, "%s, %d cards: end at %.0f over the bar at %.0f" % [screen, count, lowest, bar])
			_close(scene)
			await tree.process_frame


func test_a_phone_keeps_its_bar_after_a_wide_window() -> void:
	var scene := await _open(Vector2i(720, 1280), 7)
	var before := _bar(scene)
	expect_eq(before, [124.0, 108.0, 108.0, 108.0, -24.0], "the phone has the sizes of the scene")
	var viewport := scene.get_parent() as SubViewport
	for size: Vector2i in [Vector2i(2048, 1280), Vector2i(720, 1280)]:
		viewport.size = size
		for i in 5:
			await tree.process_frame
	expect_eq(_bar(scene), before, "back from a wide window the bar is the phone's")
	_close(scene)


func _bar(scene: Node) -> Array:
	return [scene.bottom_bar.custom_minimum_size.y, scene.own_plate.custom_minimum_size.y, scene.turn_plate.get_parent().custom_minimum_size.y,
		scene.reactions_button.custom_minimum_size.y, scene.hand_area.get_parent().offset_bottom]


func _open(screen: Vector2i, cards: int) -> Node:
	var viewport := SubViewport.new()
	viewport.size = screen
	tree.root.add_child(viewport)
	var scene: Node = load("res://src/game/scenes/table/table.tscn").instantiate()
	scene.demo_view = TableView.new()
	scene.demo_view.data = (load("res://src/game/scenes/table/demo_view.tres") as TableView).data.duplicate(true)
	scene.demo_view.data["hand"] = range(cards).map(func(rank: int) -> int: return rank * 4)
	viewport.add_child(scene)
	scene.initialize(scene._default_data())
	for i in 5:
		await tree.process_frame
	return scene


func _close(scene: Node) -> void:
	scene.deinit()
	scene.get_parent().queue_free()
