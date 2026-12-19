extends TestCase

## Club phone deck (variant «edge»): a small deck at the table's left edge, partly beyond it, between
## the rail and the hand, that never moves; its count token near its bottom right corner, whole on
## screen; the packet fan, the rank picker and the opened card in the middle of the table, the hand
## under them, however big the packet grows, never over the deck or its token; a refill after a check
## lights the deck for a moment, the opening deal does not; cards leave the smaller deck at its size.

## A phone, a low phone and a portrait tablet, in canvas units.
const SCREENS: Array[Vector2i] = [Vector2i(720, 1560), Vector2i(720, 1280), Vector2i(1536, 2048)]
const PACKETS: Array[int] = [0, 1, 3, 7, 13, 14, 26, 30, 39]


func test_deck_lies_at_the_left_edge() -> void:
	for screen in SCREENS:
		for players: int in [4, 6]:
			var what := "%s, %d players" % [screen, players]
			var base := _table_of(players)
			var scene := await _open(screen, base)
			var lay := scene.club_layout as ClubLayout
			var k: float = scene._club_scale()
			var deck := scene.deck_stack as CardStack
			var card_height := deck.card_size.y * deck.get_global_transform().get_scale().y
			expect(absf(card_height - lay.deck_card_height * k) < 0.5, "%s: the deck card is %.0f mock px tall (%.1f)" % [what, lay.deck_card_height, card_height])
			var token: float = deck.card_size.x / deck.card_size.y * lay.count_card_height * k * float(scene.count_token_share)
			expect(absf(_width(scene.deck_label) - token) < 0.5, "%s: the deck token keeps its size (%.1f, not %.1f)" % [what, _width(scene.deck_label), token])
			expect(absf(_width(scene.trick.pile_label) - token) < 0.5, "%s: the pile token keeps its size" % what)
			var edge := maxf(0.0, (scene.room_area as Control).get_global_rect().position.x)
			var base_card := deck.base_rect_global()
			var hidden := (edge - base_card.position.x) / base_card.size.x
			expect(hidden >= lay.deck_hidden - 0.01 and hidden <= lay.deck_hidden_max + 0.01, "%s: %.0f%% of the deck lies beyond the edge" % [what, hidden * 100.0])
			var mark := _rect_of(scene.deck_label)
			expect(mark.position.x >= edge + lay.deck_count_margin * k - 0.5, "%s: the deck token is whole on screen, clear of the edge" % what)
			expect(mark.get_center().x > deck.base_rect_global().get_center().x and absf(mark.get_center().y - deck.base_rect_global().end.y) < mark.size.y * 0.5, "%s: the token sits by the deck's bottom right corner" % what)
			var rail: float = (scene.club_room as ClubRoom).rail_bottom_at(edge)
			var hand_top: float = (scene.hand_frame as Control).global_position.y
			var block := base_card.merge(mark)
			expect(absf(block.get_center().y - lerpf(rail, hand_top, lay.deck_between)) < 1.0, "%s: the deck with its token lies between the rail and the hand (%.1f; rail %.1f, hand %.1f)" % [what, block.get_center().y, rail, hand_top])
			expect(deck.pack_rect_global().position.y > rail, "%s: the deck lies under the rail" % what)
			var middle := (scene.trick as Control).get_global_rect().get_center().x
			expect(absf((scene.hand_area as Control).get_global_rect().get_center().x - middle) < 1.0, "%s: the hand stands under the board's middle" % what)
			var seen := deck.pack_rect_global().intersection(Rect2(Vector2(edge, -1e6), Vector2(1e6, 2e6))).merge(mark)
			var home := _deck_rect(scene)
			for packet in PACKETS:
				var view := base.duplicate(true)
				view["deal"]["packet"] = packet
				view["deal"]["pile"] = packet + 4
				view["deal"]["phase"] = "reply" if packet > 0 else "open"
				await _show(scene, view)
				var state := "%s, packet of %d" % [what, packet]
				expect(_deck_rect(scene).is_equal_approx(home), state + ": the deck stays put")
				_expect_clear(scene, seen, state)
				var fan := _fan_rect(scene)
				if fan.has_area():
					expect(absf(fan.get_center().x - middle) < 1.5, "%s: the fan stands in the middle (%.1f, board %.1f)" % [state, fan.get_center().x, middle])
				if packet == 39:
					expect_eq(_rows(scene), [13, 13, 13], state + ": three rows of 13")
			var pick := base.duplicate(true)
			pick["deal"].merge({"phase": "open", "claim": -1, "packet": 0, "pile": 0, "packets": [], "opener": 0}, true)
			await _show(scene, pick)
			expect(scene.picker.visible, what + ": the rank picker is up")
			expect(not scene.picker.get_global_rect().intersects(seen), what + ": the rank picker keeps clear of the deck")
			expect(absf(_rect_of(scene.picker).get_center().x - middle) < 1.5, what + ": the rank picker stands in the middle")
			expect(_deck_rect(scene).is_equal_approx(home), what + ": the deck stays put under the picker")
			var opened := base.duplicate(true)
			opened["deal"]["phase"] = "reveal"
			opened["deal"]["reveal"] = {"card": 21, "pick": 0, "truth": false, "checker": 0, "loser": 1, "count": 11, "rank": 11}
			await _show(scene, opened)
			expect(_deck_rect(scene).is_equal_approx(home), what + ": the deck stays put through a check")
			expect(not _rect_of(scene.trick.reveal_slot).intersects(seen), what + ": the opened card keeps clear of the deck")
			var at: float = (scene.trick as Control).global_position.x + (scene.trick._center as Vector2).x
			expect(absf(at - middle) < 1.5, what + ": the check opens on the fan in the middle")
			await _close(scene)


## Landscape keeps its own deck: whole on the cloth at the board's low left.
func test_landscape_keeps_the_deck_on_the_cloth() -> void:
	var scene := await _open(Vector2i(2048, 1280), _table_of(6))
	var deck := scene.deck_stack as CardStack
	var board := (scene.trick as Control).get_global_rect()
	expect(board.encloses(deck.pack_rect_global()), "the whole deck lies on the board")
	await _close(scene)


func test_refill_lights_the_deck_briefly() -> void:
	var base := _table_of(4)
	var scene := await _open(Vector2i(720, 1280), base)
	var light := scene.deck_light as Control
	expect(not light.visible, "the deck is not lit at rest")
	var refill := base.duplicate(true)
	refill["seats"][3]["cards"] = int(refill["seats"][3]["cards"]) + 2
	refill["deal"]["deck"] = int(refill["deal"]["deck"]) - 2
	scene.match_events.ev_view.emit(refill, [{"t": "draw", "seat": 3, "count": 2}])
	await tree.create_timer(0.35).timeout
	expect(light.visible and light.self_modulate.a > 0.2, "a refill lights the deck")
	expect(light.get_global_rect().encloses((scene.deck_stack as CardStack).pack_rect_global()), "the light surrounds the deck")
	await _wait_idle(scene)
	await tree.create_timer(scene.deck_light_sec + 3.0 * light.fade_sec).timeout
	expect(not light.visible, "the light goes out soon after")
	await _close(scene)

	var deal := base.duplicate(true)
	deal["deal"]["deck"] = 20
	scene = await _open(Vector2i(720, 1280), base)
	light = scene.deck_light as Control
	scene.match_events.ev_view.emit(deal, [{"t": "deal", "seat": -1, "count": 2}, {"t": "draw", "seat": 3, "count": 2}])
	var lit := false
	for i in 40:
		await tree.process_frame
		lit = lit or light.visible
	expect(not lit, "dealing out a new deal leaves the deck unlit")
	await _close(scene)


## The flight starts as the deck's top card (its size and tilt) and grows smoothly on the way.
func test_cards_leave_the_small_deck_at_its_size() -> void:
	var base := _table_of(4)
	var scene := await _open(Vector2i(720, 1280), base)
	var deck := scene.deck_stack as CardStack
	var deck_height := deck.card_size.y * deck.get_global_transform().get_scale().y
	var deck_turn := deck.card_turn()
	var deck_center := deck.top_center_global()
	var view := base.duplicate(true)
	view["hand"] = view["hand"] + [2]
	view["seats"][0]["cards"] = view["hand"].size()
	view["seats"][3]["cards"] = int(view["seats"][3]["cards"]) + 1
	view["deal"]["deck"] = int(view["deal"]["deck"]) - 2
	scene.match_events.ev_view.emit(view, [{"t": "draw", "seat": 3, "count": 1}, {"t": "draw", "seat": 0, "count": 1, "cards": [2]}])
	var heights := {}
	var first_turn := {}
	var first_at := {}
	for i in 240:
		await tree.process_frame
		for node: Node in scene.motion.get_children():
			if not node.has_meta("card_flight") or not (node as Control).visible:
				continue
			var card := node.get_node("Card") as Control
			var id := node.get_instance_id()
			if not heights.has(id):
				heights[id] = []
				first_turn[id] = card.rotation
				first_at[id] = card.get_global_transform() * (card.size * 0.5)
			(heights[id] as Array).append(card.size.y * card.get_global_transform().get_scale().y)
		if not scene.get("_busy") and i > 30 and scene.motion.get_children().all(func(n: Node) -> bool: return not n.has_meta("card_flight")):
			break
	expect_eq(heights.size(), 2, "two cards leave the deck")
	for id: int in heights:
		var steps: Array = heights[id]
		expect(absf(float(steps[0]) - deck_height) < deck_height * 0.08, "a card lifts off at the deck card's size (%.1f, deck %.1f)" % [steps[0], deck_height])
		expect(absf(angle_difference(float(first_turn[id]), deck_turn)) < 0.16, "it lifts off at the deck's tilt (%.2f, deck %.2f)" % [first_turn[id], deck_turn])
		var jump := 0.0
		for j in range(1, steps.size()):
			jump = maxf(jump, absf(float(steps[j]) - float(steps[j - 1])) / float(steps[j - 1]))
		expect(jump < 0.15, "its size changes smoothly (largest step %.0f%%)" % (jump * 100.0))
		expect((first_at[id] as Vector2).distance_to(deck_center) < deck_height * 0.2, "it lifts off where the deck's top card lies, partly beyond the edge (%s, deck %s)" % [first_at[id], deck_center])
	await _close(scene)


func _expect_clear(scene: Node, seen: Rect2, what: String) -> void:
	for back: Control in scene.trick.backs.get_children():
		if back.is_visible_in_tree() and _rect_of(back).intersects(seen):
			expect(false, "%s: a packet card covers the deck or its token" % what)
			return
	if scene.trick.pile_label.is_visible_in_tree():
		expect(not _rect_of(scene.trick.pile_label).intersects(seen), what + ": the pile token keeps clear of the deck")
	expect(true, what + ": the packet keeps clear of the deck")


func _fan_rect(scene: Node) -> Rect2:
	var out := Rect2()
	for back: Control in scene.trick.backs.get_children():
		if back.is_visible_in_tree():
			out = _rect_of(back) if not out.has_area() else out.merge(_rect_of(back))
	return out


## Cards per row of the fan (rows share their cards' pivot height).
func _rows(scene: Node) -> Array:
	var rows := {}
	for back: Control in scene.trick.backs.get_children():
		var y := snappedf(back.position.y, 0.5)
		rows[y] = int(rows.get(y, 0)) + 1
	return rows.values()


func _deck_rect(scene: Node) -> Rect2:
	return ((scene.deck_stack as CardStack).get_parent() as Control).get_global_rect()


static func _rect_of(node: Control) -> Rect2:
	return node.get_global_transform() * Rect2(Vector2.ZERO, node.size)


static func _width(node: Control) -> float:
	return node.size.x * node.get_global_transform().get_scale().x


func _table_of(players: int) -> Dictionary:
	var view: Dictionary = (load("res://src/game/scenes/table/demo_view.tres") as TableView).data.duplicate(true)
	while view["seats"].size() < players:
		var seat: Dictionary = view["seats"][1].duplicate(true)
		seat["seat"] = view["seats"].size()
		view["seats"].append(seat)
	while view["seats"].size() > players:
		view["seats"].pop_back()
	view["deal"]["last"] = 1
	return view


func _open(screen: Vector2i, view: Dictionary) -> Node:
	var viewport := SubViewport.new()
	viewport.size = screen
	tree.root.add_child(viewport)
	var scene: Node = load("res://src/game/scenes/table/table.tscn").instantiate()
	scene.demo_view = TableView.new()
	scene.demo_view.data = view.duplicate(true)
	viewport.add_child(scene)
	scene.initialize(scene._default_data())
	for i in 5:
		await tree.process_frame
	return scene


func _close(scene: Node) -> void:
	scene.deinit()
	scene.get_parent().queue_free()
	await tree.process_frame


func _show(scene: Node, view: Dictionary) -> void:
	scene.match_events.ev_view.emit(view, [])
	for i in 2:
		await tree.process_frame


func _wait_idle(scene: Node, limit_sec: float = 8.0) -> void:
	var waited := 0.0
	while scene.get("_busy") and waited < limit_sec:
		await tree.create_timer(0.1).timeout
		waited += 0.1
