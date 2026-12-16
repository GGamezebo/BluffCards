extends TestCase

## The table and the hand never rescale: however many cards are thrown, piled or held, only their
## arrangement changes. Sizes may differ between screens, never within one.

## A phone, a low phone and a 16:10 window, in canvas units.
const SCREENS: Array[Vector2i] = [Vector2i(720, 1560), Vector2i(720, 1280), Vector2i(2048, 1280)]
const PACKETS: Array[int] = [0, 1, 3, 6, 13, 14, 30, 39]
## Cards per rank, rank by rank.
const HANDS: Array = [[1], [1, 1, 1, 1, 1, 1, 1], [4, 3], [2, 1, 2, 2, 1, 2, 2, 1, 2, 1, 2, 2, 1], [3, 3, 3, 3, 3, 3, 3, 3, 3, 3, 3, 3, 3]]


func test_cards_and_table_keep_their_size() -> void:
	for screen in SCREENS:
		for players: int in [2, 4, 6]:
			var what := "%s, %d players" % [screen, players]
			var base := _table_of(players)
			var scene := await _open(screen, base)
			var sizes := _sizes(scene)
			for packet in PACKETS:
				var view := base.duplicate(true)
				view["deal"]["packet"] = packet
				view["deal"]["pile"] = packet + 4
				view["deal"]["phase"] = "reply" if packet > 0 else "open"
				await _show(scene, view)
				_expect_same(scene, sizes, "%s, packet of %d" % [what, packet])
			for hand: Array in HANDS:
				var view := base.duplicate(true)
				view["hand"] = _cards(hand)
				await _show(scene, view)
				_expect_same(scene, sizes, "%s, hand of %d" % [what, view["hand"].size()])
			var opened := base.duplicate(true)
			opened["deal"]["phase"] = "reveal"
			opened["deal"]["reveal"] = {"card": 21, "truth": false, "checker": 0, "loser": 1, "count": 11, "rank": 11}
			await _show(scene, opened)
			_expect_same(scene, sizes, what + ", a check")
			expect(absf(scene.trick.reveal_card.size.y - sizes["packet card"]) < 0.5, what + ": the opened card is as big as the closed ones")
			scene.deinit()
			scene.get_parent().queue_free()
			await tree.process_frame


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


func _show(scene: Node, view: Dictionary) -> void:
	scene.match_events.ev_view.emit(view, [])
	for i in 2:
		await tree.process_frame


func _sizes(scene: Node) -> Dictionary:
	var trick := scene.trick as TrickView
	var seat := (scene.get("_seat_nodes") as Dictionary).values()[0] as Control
	var deck := scene.deck_stack as CardStack
	return {
		"hand card": (scene.hand.fan.get_child(0) as Control).size.y,
		"packet card": trick.reveal_card.size.y,
		"pile card": trick.pile_view.card_size.y,
		"deck card": deck.card_size.y * deck.scale.y,
		"seat width": seat.size.x * seat.scale.x,
		"board height": trick.size.y,
		"hand area height": (scene.hand_area as Control).size.y,
	}


func _expect_same(scene: Node, expected: Dictionary, what: String) -> void:
	var sizes := _sizes(scene)
	for part: String in expected:
		expect(absf(float(sizes[part]) - float(expected[part])) < 0.5, "%s: %s keeps its size (%.1f, was %.1f)" % [what, part, sizes[part], expected[part]])
	for back: Control in scene.trick.backs.get_children():
		if absf(back.size.y * back.scale.y - float(expected["packet card"])) > 0.5:
			expect(false, "%s: a thrown card is %.1f tall, not %.1f" % [what, back.size.y * back.scale.y, expected["packet card"]])
			return


func _cards(per_rank: Array) -> Array:
	var cards: Array = []
	for rank in per_rank.size():
		for suit in int(per_rank[rank]):
			cards.append(rank * 4 + suit)
	return cards
