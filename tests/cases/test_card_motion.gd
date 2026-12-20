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

func test_turn_spark_reaches_the_rim_before_fading() -> void:
	var scene := await _open()
	var motion := scene.motion as TableMotion
	var events := []
	motion.ev_token_left.connect(func(kind: StringName) -> void: events.append(["left", kind]))
	motion.ev_token_landed.connect(func(kind: StringName) -> void: events.append(["landed", kind]))
	var face: Rect2 = scene._seat_nodes[1].portrait_rect_global()
	var target: Vector2 = scene._turn_anchor(1, 0)
	expect(is_equal_approx(target.distance_to(face.get_center()), face.size.x * 0.5), "turn lands on the portrait rim")
	await motion.pass_turn(scene._turn_anchor(0, 1), target)
	expect_eq(events, [["left", &"turn"], ["landed", &"turn"]], "one sound event at either end")
	var token := motion.get_child(0)
	expect(token.get_node("Spark").global_position.is_equal_approx(target), "spark arrives at its target")
	expect(not token.get_node("Trail").visible, "trail is gone at handover")
	await tree.create_timer(motion.afterglow_sec + 0.12).timeout
	expect_eq(motion.get_child_count(), 0, "afterglow cleans up")
	scene.deinit()
	scene.get_parent().queue_free()
	await tree.process_frame


func test_play_cards_land_and_server_queue_resumes() -> void:
	var scene := await _open()
	var next: Dictionary = scene.demo_view.data.duplicate(true)
	var played: Array = [8, 17, 27]
	next["hand"] = [34, 38, 43, 48]
	next["seats"][0]["cards"] = 4
	next["deal"]["last"] = 0
	next["deal"]["actor"] = 1
	next["deal"]["pile"] = 14
	var first := scene.hand.fan.get_child(0) as CardFace
	scene.match_events.ev_view.emit(next, [{"t": "play", "seat": 0, "count": 3, "cards": played, "rank": 11}])
	expect(first.modulate.a == 1.0, "played card stays in the hand until its flight lifts off")
	var stand_ins: Array = scene.trick.stack_layer.get_children().filter(func(node: Node) -> bool: return node.has_meta("stack_flight"))
	expect(not stand_ins.is_empty() and stand_ins.all(func(node: Control) -> bool: return node.visible), "outgoing packet shows its stand-ins at once")
	await tree.process_frame
	await tree.process_frame
	expect(first.modulate.a == 0.0, "confirmed played card leaves the hand visually")
	var lifted: Array = scene.motion.get_children().filter(func(node: Node) -> bool: return node.has_meta("packet_flight") and node.visible)
	expect(not lifted.is_empty(), "the first flight is in the air as the card leaves the hand")
	expect((scene.hand.fan.get_child(3) as Control).modulate.a == 1.0, "unplayed cards stay visible")
	await tree.create_timer(0.35).timeout
	expect(scene.get("_busy"), "input stays locked while cards travel")
	var incoming: Array = scene.motion.get_children().filter(func(node: Node) -> bool: return node.has_meta("packet_flight"))
	var outgoing: Array = scene.trick.stack_layer.get_children().filter(func(node: Node) -> bool: return node.has_meta("stack_flight"))
	expect_eq(incoming.size(), 3, "packet uses individual flying cards")
	for flight in incoming:
		var back := flight.get_node("Card/Back") as CardBack
		expect_eq(back.claim_rank, 11, "public rank is already on the flying back")
		expect(back.get_node_or_null("ClaimFace/Corner") == null, "no corner markings on the claimed back")
	expect_eq(outgoing.size(), 3, "previous packet stacks concurrently with incoming cards")
	expect_eq(scene.trick.pile_view.card_count, 8, "stored pile excludes the last packet before landing")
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
	expect_eq(scene.trick.pile_label.text, "11", "queued server update is not lost (the token counts the stacked pile)")
	expect_eq(scene.trick.pile_view.card_count, 11, "old packet joins pile exactly once")
	scene.deinit()
	scene.get_parent().queue_free()
	await tree.process_frame


func test_pile_growth_and_reset_follow_server_state() -> void:
	var scene := await _open()
	var view: Dictionary = scene.demo_view.data.duplicate(true)
	var pile := scene.trick.pile_view as PileView
	var previous_layers := 0
	for count in [1, 8, 20, 39]:
		view["deal"]["pile"] = count + 3
		scene.match_events.ev_view.emit(view.duplicate(true), [])
		expect_eq(pile.card_count, count, "pile renders only older packets")
		expect_eq(pile.stack.count, count, "the crosswise pile holds the earlier packets")
		expect(pile.stack.shown_layers() >= previous_layers, "more cards make a thicker pile")
		previous_layers = pile.stack.shown_layers()
		expect(is_equal_approx(pile.rest_turn, PI * 0.5), "the pile's cards lie crosswise")
		expect_eq(scene.trick.pile_label.text, str(count), "the token counts only the stacked pile, not the fan")
		var token: Rect2 = scene.trick.pile_label.get_global_rect()
		var edge := pile.stack.bottom_center_global()
		expect(absf(token.get_center().x - edge.x) < 1.5, "the count token sits on the pile's middle")
		expect(pile.top_rect_global().get_center().y < token.get_center().y, "the pile lies above its count")
		expect(is_equal_approx(token.size.x, token.size.y), "the count token is round")
	view["deal"]["pile"] = 0
	view["deal"]["packet"] = 0
	view["deal"]["phase"] = "open"
	scene.match_events.ev_view.emit(view, [])
	expect_eq(pile.card_count, 0, "new round clears the accumulated pile")
	expect(scene.trick.outgoing_packet().is_empty(), "new round has no old packet to stack")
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


func test_landing_handover_never_leaves_a_see_through_card() -> void:
	var motion := TableMotion.new()
	tree.root.add_child(motion)
	for matched in [false, true]:
		var node := motion.flying_card_scene.instantiate() as Control
		motion.add_child(node)
		var target := Control.new()
		target.size = Vector2(80, 112)
		motion.add_child(target)
		var flight := {"start": Rect2(0, 400, 80, 112), "target": target, "match": matched}
		var card := node.get_node("Card") as Control
		var clear := 0
		for step in 101:
			motion._pose(node, flight, 0, step / 100.0, 60.0)
			if target.modulate.a < 0.999 and card.modulate.a < 0.999:
				clear += 1
		expect_eq(clear, 0, "flight or resting card is opaque at every point of the landing (match=%s)" % matched)
		expect(is_equal_approx(target.modulate.a, 1.0) and card.modulate.a < 0.01, "the resting card takes over at contact")
	motion.queue_free()
	await tree.process_frame
