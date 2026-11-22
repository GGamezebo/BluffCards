extends TestCase

## The whole packet on the felt however big it is.


func _open() -> Node:
	var viewport := SubViewport.new()
	viewport.size = Vector2i(720, 1280)
	tree.root.add_child(viewport)
	var scene: Node = load("res://src/game/scenes/table/table.tscn").instantiate()
	viewport.add_child(scene)
	scene.initialize(scene._default_data())
	for i in 5:
		await tree.process_frame
	return scene


func _close(scene: Node) -> void:
	scene.deinit()
	scene.get_parent().queue_free()
	await tree.process_frame


func _wait_idle(scene: Node, limit_sec: float = 8.0) -> void:
	var waited := 0.0
	while scene.get("_busy") and waited < limit_sec:
		await tree.create_timer(0.1).timeout
		waited += 0.1

## Every back sits inside the packet slot and keeps a strip wide enough to hit.
func _expect_packet_fits(trick: TrickView, count: int, what: String) -> void:
	var slot := trick.backs.get_global_rect().grow(2.0)
	var backs := trick.backs.get_children()
	expect_eq(backs.size(), count, what + ": every card of the packet is on the felt")
	var inside := backs.all(func(back: Node) -> bool: return slot.encloses((back as Control).get_global_rect()))
	expect(inside, what + ": the packet stays inside its slot")
	var narrowest := INF
	for i in range(1, backs.size()):
		var a := (backs[i - 1] as Control).get_global_rect()
		var b := (backs[i] as Control).get_global_rect()
		if is_equal_approx(a.position.y, b.position.y):
			narrowest = minf(narrowest, b.position.x - a.position.x)
	expect(narrowest >= trick.min_strip_px - 0.5, what + ": each back keeps a strip to tap")


func test_big_packet_shows_every_card() -> void:
	var scene := await _open()
	var trick := scene.trick as TrickView
	for packet in [5, 9, 16, 30]:
		for actor in [2, 0]:
			var view: Dictionary = scene.demo_view.data.duplicate(true)
			view["deal"]["packet"] = packet
			view["deal"]["pile"] = packet + 4
			view["deal"]["last"] = 1
			view["deal"]["actor"] = actor
			scene.match_events.ev_view.emit(view, [])
			await tree.process_frame
			_expect_packet_fits(trick, packet, "%d cards, %s" % [packet, "picking" if actor == 0 else "watching"])
	await _close(scene)


func test_big_opponent_packet_flies_card_by_card() -> void:
	var scene := await _open()
	var next: Dictionary = scene.demo_view.data.duplicate(true)
	next["seats"][1]["cards"] = 14
	next["deal"]["last"] = 1
	next["deal"]["actor"] = 2
	next["deal"]["packet"] = 9
	next["deal"]["pile"] = 20
	(scene.get("_seat_nodes") as Dictionary)[1].show_counts(23, 0)
	scene.match_events.ev_view.emit(next, [{"t": "play", "seat": 1, "count": 9, "rank": 11}])
	await tree.create_timer(0.3).timeout
	var flights: Array = scene.motion.get_children().filter(func(node: Node) -> bool: return node.has_meta("packet_flight"))
	expect_eq(flights.size(), 9, "nine cards fly, not five")
	await _wait_idle(scene)
	_expect_packet_fits(scene.trick, 9, "landed packet")
	await _close(scene)
