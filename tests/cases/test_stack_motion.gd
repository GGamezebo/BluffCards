extends TestCase

## Hand stacks at the seats, the deck stack, cards taken into the hand and the full-screen four.

const PILE_MINE := [44, 45, 46, 47, 9, 10, 20, 30, 31, 40, 50]


func _open(entrance: Array = []) -> Node:
	var viewport := SubViewport.new()
	viewport.size = Vector2i(720, 1280)
	tree.root.add_child(viewport)
	var scene: Node = load("res://src/game/scenes/table/table.tscn").instantiate()
	scene.table_view.entrance_events = entrance.duplicate(true)
	viewport.add_child(scene)
	scene.initialize(scene._default_data())
	for i in 5:
		await tree.process_frame
	return scene


func _close(scene: Node) -> void:
	scene.deinit()
	scene.get_parent().queue_free()
	await tree.process_frame


func _seat(scene: Node, seat: int) -> TableSeat:
	return (scene.get("_seat_nodes") as Dictionary).get(seat)


func _wait_idle(scene: Node, limit_sec: float = 8.0) -> void:
	var waited := 0.0
	while scene.get("_busy") and waited < limit_sec:
		await tree.create_timer(0.1).timeout
		waited += 0.1


func _reveal(scene: Node, card: int, truth: bool, loser: int) -> Dictionary:
	var view: Dictionary = scene.demo_view.data.duplicate(true)
	view["deal"]["phase"] = "reveal"
	view["deal"]["reveal"] = {"card": card, "truth": truth, "checker": 0, "loser": loser, "count": 11}
	scene.match_events.ev_view.emit(view.duplicate(true), [{"t": "reveal", "seat": 0, "card": card, "truth": truth, "loser": loser, "count": 11, "rank": 11}])
	await _wait_idle(scene)
	view["deal"]["phase"] = "open"
	view["deal"]["reveal"] = null
	view["deal"]["pile"] = 0
	view["deal"]["packet"] = 0
	view["deal"]["actor"] = 1
	return view


func test_seats_and_deck_show_stacks() -> void:
	var scene := await _open()
	var ira := _seat(scene, 1)
	expect_eq(ira.hand_stack.count, 5, "seat stack holds the opponent's cards")
	expect_eq(ira.info_label.text, "5", "card count is separate from the minus badge")
	expect(_seat(scene, 3).hand_stack.shown_layers() < ira.hand_stack.shown_layers(), "fewer cards make a thinner stack")
	expect_eq(scene.deck_stack.count, 22, "deck is a stack of the remaining cards")
	expect(scene.deck_stack.shown_layers() > 1, "deck shows depth")
	await _close(scene)


func test_opponent_cards_leave_their_stack() -> void:
	var scene := await _open()
	var next: Dictionary = scene.demo_view.data.duplicate(true)
	next["seats"][1]["cards"] = 2
	next["deal"]["last"] = 1
	next["deal"]["actor"] = 2
	next["deal"]["pile"] = 14
	var ira := _seat(scene, 1)
	var stack_center := ira.stack_rect().get_center()
	scene.match_events.ev_view.emit(next, [{"t": "play", "seat": 1, "count": 3, "rank": 11}])
	await tree.create_timer(0.2).timeout
	var flights: Array = scene.motion.get_children().filter(func(node: Node) -> bool: return node.has_meta("packet_flight") and (node as Control).visible)
	expect(not flights.is_empty(), "opponent cards are in the air")
	var first := flights[0] as Control
	expect(first.get_global_rect().get_center().distance_to(stack_center) < first.get_global_rect().get_center().distance_to(scene.trick.center_global()), "cards start at the seat's stack")
	expect(ira.cards_shown() < 5, "the stack shrinks as cards leave")
	await _wait_idle(scene)
	expect_eq(ira.hand_stack.count, 2, "stack matches the server count")
	await _close(scene)


func test_draw_flies_from_deck_into_hand_and_stack() -> void:
	var scene := await _open()
	var view: Dictionary = scene.demo_view.data.duplicate(true)
	view["hand"] = [8, 17, 27, 34, 38, 43, 48, 2, 3]
	view["seats"][0]["cards"] = 9
	view["seats"][3]["cards"] = 5
	view["deal"]["deck"] = 17
	scene.match_events.ev_view.emit(view, [
		{"t": "draw", "seat": 0, "count": 2, "cards": [2, 3]},
		{"t": "draw", "seat": 3, "count": 3},
	])
	expect_eq(scene.deck_label.text, "22", "deck starts with the cards to deal")
	var hand := scene.hand as HandView
	var incoming: Array = hand.fan.get_children().filter(func(card: Node) -> bool: return (card as CardFace).card in [2, 3])
	expect_eq(incoming.size(), 2, "new cards have their places in the hand")
	expect(incoming.all(func(card: Node) -> bool: return (card as Control).modulate.a == 0.0), "places wait hidden for the flights")
	await tree.create_timer(0.3).timeout
	expect(int(scene.deck_label.text) < 22, "deck shrinks card by card")
	await _wait_idle(scene)
	expect_eq(scene.deck_label.text, "17", "deck matches the server")
	expect_eq(scene.deck_stack.count, 17, "deck stack matches the server")
	expect_eq(_seat(scene, 3).hand_stack.count, 5, "opponent stack grew")
	incoming = hand.fan.get_children().filter(func(card: Node) -> bool: return (card as CardFace).card in [2, 3])
	expect(incoming.all(func(card: Node) -> bool: return (card as Control).modulate.a == 1.0), "drawn cards rest in the hand")
	expect_eq(hand.fan.get_child_count(), 9, "hand holds every card once")
	await _close(scene)


func test_cards_dealt_in_turn_keep_their_places() -> void:
	var scene := await _open()
	var view: Dictionary = scene.demo_view.data.duplicate(true)
	view["hand"] = [8, 17, 27, 34, 38, 43, 48, 2, 3]
	view["seats"][0]["cards"] = 9
	view["seats"][3]["cards"] = 4
	view["deal"]["deck"] = 18
	scene.match_events.ev_view.emit(view, [
		{"t": "draw", "seat": 3, "count": 1}, {"t": "draw", "seat": 0, "count": 1, "cards": [2]},
		{"t": "draw", "seat": 3, "count": 1}, {"t": "draw", "seat": 0, "count": 1, "cards": [3]},
	])
	var fan: Control = scene.hand.fan
	var incoming := fan.get_children().filter(func(card: Node) -> bool: return (card as CardFace).card in [2, 3])
	expect_eq(incoming.size(), 2, "both own cards have their places from the start")
	expect(incoming.all(func(card: Node) -> bool: return (card as Control).modulate.a == 0.0), "hidden until they land")
	await _wait_idle(scene)
	expect_eq(scene.deck_label.text, "18", "the deck matches the server")
	expect_eq(_seat(scene, 3).hand_stack.count, 4, "the opponent's cards landed")
	expect_eq(fan.get_child_count(), 9, "every own card once")
	await _close(scene)


func test_collected_pile_lands_in_my_hand_then_four_burns() -> void:
	var scene := await _open()
	var view := await _reveal(scene, 45, true, 0)
	var counts: Array[int] = []
	scene.four_burst.ev_card_departed.connect(func(_i: int) -> void: counts.append(scene._shown_cards))
	var hand: Array = [8, 17, 27, 34, 38, 43, 48, 9, 10, 20, 30, 31, 40, 50]
	view["hand"] = hand
	view["seats"][0]["cards"] = hand.size()
	view["seats"][0]["minus"] = [0, 11]
	view["deal"]["dead"] = [{"rank": 0, "seat": 0}, {"rank": 1, "seat": 1}, {"rank": 11, "seat": 0}]
	scene.match_events.ev_view.emit(view, [
		{"t": "collect", "seat": 0, "count": 11, "cards": PILE_MINE},
		{"t": "four", "seat": 0, "rank": 11, "count": 4, "cards": [44, 45, 46, 47]},
	])
	await tree.create_timer(0.15).timeout
	var faces := (scene.hand as HandView).fan.get_children().map(func(card: Node) -> int: return (card as CardFace).card)
	expect(faces.has(44) and faces.has(50), "the pile's cards get places in the hand")
	expect_eq(scene.trick.reveal_card.modulate.a, 0.0, "the opened card leaves the felt first")
	var leader := scene.motion.get_child(0) as Control
	var flying := leader.get_node("Card/Face") as CardFace
	expect_eq(flying.card, 45, "the checked king leads the collection")
	expect(leader.z_index > scene.motion.get_child(1).z_index, "the checked card stays above the pile")
	expect(flying.center_suit.size.y > 0.0, "the flying face keeps its suit")
	var burst := scene.four_burst as FourBurst
	var deadline := Time.get_ticks_msec() + 3500
	while not burst.visible and Time.get_ticks_msec() < deadline:
		await tree.process_frame
	expect(burst.visible, "the four takes the whole screen")
	expect(not scene.own_penalty_light.visible, "the penalty has faded before the four")
	var kings := burst.fan.get_children().map(func(node: Node) -> int: return (node.get_node("Card/Face") as CardFace).card)
	expect_eq(kings, [44, 45, 46, 47], "everybody sees the four kings")
	await _wait_idle(scene)
	expect(not burst.visible, "the screen clears after the four leaves")
	expect_eq(counts, [17, 16, 15, 14], "each king leaves the hand on its own lift-off")
	faces = (scene.hand as HandView).fan.get_children().map(func(card: Node) -> int: return (card as CardFace).card)
	expect(not faces.has(44) and faces.has(50), "kings left the hand, the rest stayed")
	expect_eq(faces.size(), hand.size(), "hand matches the server")
	expect_eq(scene.trick.pile_view.card_count, 0, "felt is empty")
	await _close(scene)


func test_opponent_four_shows_full_screen_and_counts_minus() -> void:
	var scene := await _open()
	var view := await _reveal(scene, 41, false, 3)
	view["seats"][3]["cards"] = 9
	view["seats"][3]["minus"] = [11]
	view["deal"]["dead"] = [{"rank": 0, "seat": 0}, {"rank": 1, "seat": 1}, {"rank": 11, "seat": 3}]
	var masha := _seat(scene, 3)
	var counts: Array[int] = []
	scene.four_burst.ev_card_departed.connect(func(_i: int) -> void: counts.append(masha.cards_shown()))
	scene.match_events.ev_view.emit(view, [
		{"t": "collect", "seat": 3, "count": 11},
		{"t": "four", "seat": 3, "rank": 11, "count": 4},
	])
	await tree.create_timer(0.45).timeout
	var flights: Array = scene.motion.get_children().filter(func(node: Node) -> bool: return node.has_meta("card_flight"))
	expect(flights.size() <= scene.motion.max_flying, "a big pile flies as a few cards")
	for i in range(1, flights.size()):
		expect(not (flights[i].get_node("Card/Face") as Control).visible, "pile cards stay face down")
	var waited := 0.0
	while not scene.four_burst.visible and waited < 3.0:
		await tree.create_timer(0.05).timeout
		waited += 0.05
	expect(scene.four_burst.visible, "opponent's four is shown to everybody")
	var burst := scene.four_burst as FourBurst
	await tree.create_timer(burst.dim_sec + 0.1).timeout
	var hole: Vector3 = (burst.dim.material as ShaderMaterial).get_shader_parameter("hole_a")
	var face := masha.portrait.get_global_rect()
	expect(Vector2(hole.x, hole.y).distance_to(burst.get_global_transform().affine_inverse() * face.get_center()) < 4.0 and hole.z > face.size.x * 0.5,
		"the spotlight finds the player who collected the four")
	expect(not masha.minus_badge.visible, "the minus waits for the «−1» to fly in")
	expect(scene.burn_strip.visible, "the rank strip slides out for the four to fly into")
	await _wait_idle(scene)
	expect(not burst.visible, "the screen clears after the penalty")
	expect(not scene.burn_strip.visible, "the rank strip hides again")
	expect_eq(masha.hand_stack.count, 9, "stack ends at the server count")
	expect_eq(counts, [12, 11, 10, 9], "the opponent loses one card at each lift-off")
	expect(masha.minus_badge.visible and masha.minus_label.text == "−1", "the minus badge updates after the four lands")
	await _close(scene)


func test_entrance_deals_from_an_empty_table() -> void:
	var events := [
		{"t": "deal", "seat": -1, "count": 1},
		{"t": "draw", "seat": 1, "count": 5},
		{"t": "draw", "seat": 2, "count": 5},
		{"t": "draw", "seat": 3, "count": 2},
		{"t": "draw", "seat": 0, "count": 7, "cards": [8, 17, 27, 34, 38, 43, 48]},
		{"t": "turn", "seat": -1, "to": 0},
	]
	var scene := await _open(events)
	expect_eq((scene.hand as HandView).fan.get_child_count(), 0, "hand starts empty")
	expect_eq(_seat(scene, 1).hand_stack.count, 0, "seats start empty")
	expect_eq(scene.deck_label.text, "41", "deck holds everything to deal")
	await _wait_idle(scene)
	expect_eq((scene.hand as HandView).fan.get_child_count(), 7, "my seven cards arrived")
	expect_eq(_seat(scene, 1).hand_stack.count, 5, "opponents got theirs")
	expect_eq(scene.deck_label.text, "22", "deck ends at the server count")
	await _close(scene)
