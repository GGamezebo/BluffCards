extends TestCase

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

func test_play_cards_land_and_server_queue_resumes() -> void:
	var scene := await _open()
	var next: Dictionary = scene.demo_view.data.duplicate(true)
	var played: Array = [8, 17, 27]
	next["hand"] = [34, 38, 43, 48]
	next["seats"][0]["cards"] = 4
	next["deal"]["last"] = 0
	next["deal"]["actor"] = 1
	var first := scene.hand.fan.get_child(0) as CardFace
	scene.match_events.ev_view.emit(next, [{"t": "play", "seat": 0, "count": 3, "cards": played, "rank": 11}])
	expect(first.modulate.a == 0.0, "confirmed played card leaves the hand visually")
	expect((scene.hand.fan.get_child(3) as Control).modulate.a == 1.0, "unplayed cards stay visible")
	await tree.create_timer(0.35).timeout
	expect(scene.get("_busy"), "input stays locked while cards travel")
	expect_eq(scene.motion.get_child_count(), 3, "packet uses individual flying cards")
	var target := scene.trick.backs.get_child(0) as Control
	var landing := target.get_global_rect()
	# An update arriving mid-flight must wait, not replace the landing controls.
	var queued := next.duplicate(true)
	queued["deal"]["pile"] = 14
	scene.match_events.ev_view.emit(queued, [])
	await tree.create_timer(1.0).timeout
	expect(not scene.get("_busy"), "queue unlocks after landing")
	expect_eq(scene.motion.get_child_count(), 0, "temporary flight visuals are released")
	expect_eq(scene.hand.fan.get_child_count(), 4, "authoritative hand is applied after landing")
	expect_eq(scene.trick.backs.get_child_count(), 3, "three resting cards remain on table")
	expect_eq((scene.trick.backs.get_child(0) as Control).get_global_rect(), landing, "landing matches final table geometry")
	expect_eq(scene.trick.pile_label.text, "В стопке 14", "queued server update is not lost")
	scene.deinit()
	scene.get_parent().queue_free()
	await tree.process_frame

func test_opponent_flight_never_displays_a_face() -> void:
	var scene := await _open()
	var next: Dictionary = scene.demo_view.data.duplicate(true)
	# Even an accidental cards field is ignored for another player's animation.
	scene.match_events.ev_view.emit(next, [{"t": "play", "seat": 1, "count": 2, "cards": [0, 1], "rank": 11}])
	await tree.create_timer(0.15).timeout
	for flight in scene.motion.get_children():
		expect(not flight.get_node("Card/Face").visible, "opponent face stays hidden")
		expect(flight.get_node("Card/Back").visible, "opponent shows a card back")
	await tree.create_timer(1.0).timeout
	scene.deinit()
	scene.get_parent().queue_free()
	await tree.process_frame
