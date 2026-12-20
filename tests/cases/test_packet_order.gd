extends TestCase

## The order of a played packet: the client shuffles the chosen cards once, the packet's slot i holds
## the i-th card of the confirmed `play.cards` (the server keeps `packet[i] = cards[i]`), a check opens
## `reveal.pick` of those slots, and the own cards are shuffled in the air on the way there.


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


func test_shuffle_is_a_permutation_and_leaves_the_input_alone() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	var chosen: Array[int] = [44, 3, 17, 9, 30, 21]
	var before := chosen.duplicate()
	for n in 20:
		var mixed := PlayOrder.shuffled(chosen, rng)
		var sorted := mixed.duplicate()
		sorted.sort()
		var want := chosen.duplicate()
		want.sort()
		expect_eq(sorted, want, "same cards, none lost or doubled")
	expect_eq(chosen, before, "the selection is not touched")
	expect_eq(PlayOrder.shuffled([5], rng), [5], "one card stays as it is")
	expect(PlayOrder.shuffled([], rng).is_empty(), "nothing to shuffle")


func test_shuffle_is_uniform_and_allows_the_original_order() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 12345
	var seen := {}
	var trials := 6000
	for n in trials:
		var key := str(PlayOrder.shuffled([1, 2, 3], rng))
		seen[key] = int(seen.get(key, 0)) + 1
	expect_eq(seen.size(), 6, "every order of three cards occurs")
	for key in seen:
		expect(absi(int(seen[key]) - trials / 6) < 220, "order %s is not favoured (%d of %d)" % [key, seen[key], trials])
	expect(int(seen.get(str([1, 2, 3]), 0)) > 0, "the original order is not forbidden")


func test_flight_sources_follow_the_confirmed_order_not_the_hand() -> void:
	var scene := await _open()
	var played: Array = [27, 8, 17]
	var fallback := Rect2(10, 20, 72, 104)
	var sources := PlayOrder.align(scene.hand.take_flight_sources(played), played, fallback)
	var ids: Array = sources.map(func(s: Dictionary) -> int: return int(s["card"]))
	expect_eq(ids, played, "source i is the i-th confirmed card, however the hand is sorted")
	var partial := PlayOrder.align([sources[2], sources[0]], played, fallback)
	expect_eq(partial[1]["card"], 8, "a missing hand node keeps its card id")
	expect_eq(partial[1]["rect"], fallback, "a missing card flies from the hand center")
	expect_eq(partial[2]["card"], 17, "the next card keeps its slot")
	scene.deinit()
	scene.get_parent().queue_free()
	await tree.process_frame


func test_each_flight_carries_its_card_to_its_own_slot() -> void:
	var scene := await _open()
	var next: Dictionary = scene.demo_view.data.duplicate(true)
	var played: Array = [27, 8, 17]
	next["hand"] = [34, 38, 43, 48]
	next["seats"][0]["cards"] = 4
	next["deal"]["last"] = 0
	next["deal"]["actor"] = 1
	next["deal"]["pile"] = 14
	scene.match_events.ev_view.emit(next, [{"t": "play", "seat": 0, "count": 3, "cards": played, "rank": 11}])
	await tree.process_frame
	await tree.process_frame
	var flights: Array = scene.motion.get_children().filter(func(node: Node) -> bool: return node.has_meta("packet_flight"))
	expect_eq(flights.size(), 3, "one flight per card")
	for i in flights.size():
		expect_eq((flights[i].get_node("Card/Face") as CardFace).card, played[i], "flight %d carries card %d" % [i, played[i]])
	await tree.create_timer(2.0).timeout
	scene.deinit()
	scene.get_parent().queue_free()
	await tree.process_frame


func test_reveal_opens_the_servers_slot_every_time() -> void:
	var holder := Control.new()
	holder.size = Vector2(600, 500)
	tree.root.add_child(holder)
	var trick := load("res://src/game/scenes/table/trick_view.tscn").instantiate() as TrickView
	holder.add_child(trick)
	trick.size = holder.size
	for pick in [0, 2, 5]:
		var view := TableView.new()
		view.data = {"deal": {"phase": "reveal", "packet": 6, "pile": 6, "claim": 3,
			"reveal": {"card": 21, "truth": false, "checker": 0, "loser": 1, "count": 6, "rank": 3, "pick": pick}}}
		var other := TableView.new()
		other.data = {"deal": {"phase": "claim", "packet": 4, "pile": 4, "claim": 3}}
		# Shown, shown again, left and shown again (a reconnect, a later view): always the same slot.
		for step in [view, view, other, view]:
			trick.render(step, false)
			await tree.process_frame
			for i in trick.backs.get_child_count():
				if step == other:
					expect(trick.backs.get_child(i).visible, "no slot is open outside a reveal")
				else:
					expect_eq(trick.backs.get_child(i).visible, i != pick, "pick %d: slot %d is %s" % [pick, i, "open" if i == pick else "closed"])
	holder.queue_free()
	await tree.process_frame


func test_own_fan_shows_the_final_order_before_turning_in_place() -> void:
	var motion := TableMotion.new()
	tree.root.add_child(motion)
	var target := Control.new()
	target.size = Vector2(80, 112)
	target.position = Vector2(300, 100)
	motion.add_child(target)
	var node := motion.flying_card_scene.instantiate() as Control
	motion.add_child(node)
	var card := node.get_node("Card") as Control
	var face := card.get_node("Face") as CardFace
	var flight := {"start": Rect2(40, 600, 80, 112), "target": target, "shuffle": true, "face_from": true}
	var previous := 80.0
	var continuous := true
	for frame in 101:
		var t := frame / 100.0
		motion._pose(node, flight, 0, t, 100.0)
		var x := TableMotion.card_rect(card).get_center().x
		continuous = continuous and x >= previous - 0.01
		previous = x
		if frame in [25, 55, 72]:
			expect(face.visible and card.scale.x >= 0.99, "face stays readable through the crossing and spread")
		if frame >= 55:
			expect(absf(x - 340.0) < 0.01, "the card turns over its own slot")
		if frame == 90:
			expect(not face.visible and card.get_node("Back").visible, "the claim replaces the face before landing")
	expect(continuous, "the card never swings back sideways")
	expect(TableMotion.card_rect(card).get_center().distance_to(target.get_global_rect().get_center()) < 0.01, "exact landing")
	motion.queue_free()
	await tree.process_frame


func test_only_an_own_packet_of_two_or_more_is_shuffled() -> void:
	var motion := TableMotion.new()
	var own := [{"card": 1}, {"card": 2}]
	expect(motion._own_fan(own, 2), "own cards are shuffled")
	expect(not motion._own_fan([{}, {}], 2), "opponent cards stay hidden")
	expect(not motion._own_fan(own.slice(0, 1), 1), "single card keeps its timing")
	motion.free()
