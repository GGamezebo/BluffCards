extends TestCase

## Narrowest strip of a fan card's rim left to tap (39 cards on a 16:9 phone; the strip runs the
## whole visible length of the card, so the tap target is a long wedge).
const MIN_RIM_PX := 20.0

## Table events without captions: the packet shows every card however big it is, a check leaves the
## opened card beside the claimant's bubble, last cards force a check, a player out greys out.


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


## `checker` opens `card` of the last packet (claimed kings, 11 cards on the felt).
func _check(scene: Node, view: Dictionary, card: int, truth: bool, checker: int, loser: int) -> void:
	var next := view.duplicate(true)
	next["deal"]["phase"] = "reveal"
	next["deal"]["reveal"] = {"card": card, "truth": truth, "checker": checker, "loser": loser, "count": 11, "rank": 11}
	scene.match_events.ev_view.emit(next, [{"t": "reveal", "seat": checker, "card": card, "truth": truth, "loser": loser, "count": 11, "rank": 11}])


## The opened card lies face up beside the claim until the pile moves.
func test_outer_card_flips_without_clearing_the_packet() -> void:
	var scene := await _open()
	var trick := scene.trick as TrickView
	var view: Dictionary = scene.demo_view.data.duplicate(true)
	var reveal := {"card": 44, "truth": true, "pick": 0, "checker": 0, "count": 11, "rank": 11}
	view.deal.phase = "reveal"
	view.deal.reveal = reveal
	var event := reveal.duplicate()
	event.merge({"seat": 0, "t": "reveal"})
	var other := trick.backs.get_child(2) as CardBack
	var initial := other.get_global_transform()
	scene.match_events.ev_view.emit(view, [event])
	await tree.create_timer(0.18).timeout
	expect(other.is_visible_in_tree() and initial.is_equal_approx(other.get_global_transform()), "neighbours stay in place during the lift")
	expect(trick.flip_dim.visible and trick.flip_light.visible, "focus appears during the lift")
	expect(trick.flip_light.get_rect().get_center().is_equal_approx(trick.reveal_slot.position + trick.reveal_slot.size * 0.5), "light follows the outer card")
	expect(trick.reveal_back.visible and not trick.reveal_card.visible, "first half shows only the claim")
	await _wait_idle(scene)
	expect(not trick.backs.get_child(0).visible and trick.backs.get_child(1).visible, "server index chooses the outer slot")
	expect(not trick.flip_dim.visible and trick.flip_light.visible, "only the halo stays after the flip")
	expect(trick.reveal_card.visible and not trick.lift_shadow.visible, "the face settles without a floating shadow")
	expect(trick.reveal_slot.modulate.r > 1.0, "the revealed face stays slightly brighter")
	expect(is_equal_approx(trick.flip_light.self_modulate.a, trick.check_light.CARD_POWER * trick.loss_boost), "the outer card keeps the loss brightness after a failed check")
	var sources := trick.loose_sources()
	expect(trick.flip_light.visible, "preparing collection keeps the light")
	sources[0]["depart"].call()
	trick._layout_backs()
	expect(not trick.flip_light.visible, "the halo leaves with the card and stays off")
	await _close(scene)


func test_opened_card_stays_beside_the_claim() -> void:
	var scene := await _open()
	var trick := scene.trick as TrickView
	var masha: TableSeat = (scene.get("_seat_nodes") as Dictionary)[3]
	var back := trick.backs.get_child(0) as Control
	var closed := back.size * back.scale
	# I check Маша's kings: a five opens.
	_check(scene, scene.demo_view.data, 21, false, 0, 3)
	await _wait_idle(scene)
	expect(trick.reveal_slot.visible and trick.reveal_card.card == 21, "the opened card waits for the pile to move")
	expect(trick.reveal_card.scale.is_equal_approx(Vector2.ONE), "it has turned over")
	expect(trick.reveal_card.size.is_equal_approx(closed), "it is as big as the closed ones")
	expect_eq(trick.backs.get_child_count(), 3, "the original packet keeps its slots")
	expect_eq(trick.loose_sources().size(), 3, "the opened card and two neighbours leave exactly once")
	expect(not trick.backs.get_child(1).visible and trick.backs.get_child(0).visible and trick.backs.get_child(2).visible, "only the opened slot is hidden")
	expect(masha.bubble.visible and masha.bubble.label.text == Cards.shout(11, 3), "the claim stays over the claimant: the two tell a bluff")
	await _close(scene)


func _lane_item(body: Rect2, tip_x: float, span: Vector2, grade: bool) -> Dictionary:
	return {"body": body, "tip": Vector2(tip_x, body.end.y + 17.0), "inset": 20.0, "span": span, "grade": grade}


## A reaction that would cover a claim rises above it (tail stretched, kept on its own portrait);
## no room above or no way for the tail → it hides; what touches nothing stays.
func test_bubble_lanes_keep_the_claim_clear() -> void:
	var claim := _lane_item(Rect2(100, 50, 100, 40), 150.0, Vector2(110, 190), true)
	var near := _lane_item(Rect2(160, 60, 100, 40), 200.0, Vector2(170, 230), false)
	var lane: Dictionary = BubbleLanes.resolve([claim, near], [], 0.0, 6.0)[1]
	expect(not lane["hidden"] and is_equal_approx(lane["dy"], -56.0), "the reaction rises just clear of the claim")
	expect(lane["tail_x"] >= 170.0 and lane["tail_x"] <= 230.0, "its tail still points at its own portrait")
	var tail_zone := Rect2(lane["tail_x"] - BubbleLanes.TAIL_HALF, 44.0, BubbleLanes.TAIL_HALF * 2.0, 73.0)
	expect(not tail_zone.grow(6.0).intersects(Rect2(100, 50, 100, 57)), "the stretched tail does not cross the claim")
	expect(BubbleLanes.resolve([claim, near], [], 30.0, 6.0)[1]["hidden"], "no room above: the reaction hides, the claim stays")
	near["span"] = Vector2(170, 190)
	expect(BubbleLanes.resolve([claim, near], [], 0.0, 6.0)[1]["hidden"], "a tail that cannot reach its portrait past the claim hides the reaction")
	var far := _lane_item(Rect2(400, 60, 100, 40), 450.0, Vector2(410, 490), false)
	var kept: Dictionary = BubbleLanes.resolve([claim, far], [], 0.0, 6.0)[1]
	expect(not kept["hidden"] and kept["dy"] == 0.0 and kept["tail_x"] == 450.0, "a bubble that touches nothing stays where it was")
	expect(BubbleLanes.resolve([claim], [], 0.0, 6.0)[0]["dy"] == 0.0, "a claim never moves")


## Phone, six players: the right end seat's reaction used to cover the neighbour's claim.
func test_reaction_does_not_cover_the_neighbours_claim() -> void:
	var viewport := SubViewport.new()
	viewport.size = Vector2i(320, 568)
	# Mirror the project's expand stretch instead of drawing 720-wide UI in 320 logical units.
	viewport.size_2d_override = Vector2i(721, 1280)
	viewport.size_2d_override_stretch = true
	tree.root.add_child(viewport)
	var view: Dictionary = (load("res://src/game/scenes/table/demo_view.tres") as TableView).data.duplicate(true)
	while view["seats"].size() < 6:
		var seat: Dictionary = view["seats"][1].duplicate(true)
		seat["seat"] = view["seats"].size()
		seat["avatar"] = view["seats"].size() + 1
		view["seats"].append(seat)
	view["deal"]["actor"] = 5
	view["deal"]["last"] = 4
	var scene: Node = load("res://src/game/scenes/table/table.tscn").instantiate()
	scene.demo_view = TableView.new()
	scene.demo_view.data = view
	viewport.add_child(scene)
	scene.initialize(scene._default_data())
	await tree.create_timer(0.6).timeout
	var seats := scene.get("_seat_nodes") as Dictionary
	var claimant: TableSeat = seats[4]
	var talker: TableSeat = seats[5]
	expect(claimant.bubble.visible, "the neighbour claims")
	var claim_rect := claimant.lane_info()["body"] as Rect2
	scene._show_bubble(5, "Проверяй, не бойся", null)
	var own_body := talker.lane_info()["body"] as Rect2
	var own_foot := Rect2(own_body.position, own_body.size + Vector2(0.0, talker.bubble.tail_length))
	expect(own_foot.intersects(claim_rect), "the scene reproduces the overlap")
	await tree.create_timer(0.3).timeout
	expect(claimant.bubble.visible and talker.bubble.visible, "both neighbours remain readable")
	var claim_rect_now := Rect2(claimant.bubble.global_position, claimant.bubble.size)
	if talker.bubble.visible:
		var now := Rect2(talker.bubble.global_position, talker.bubble.size)
		expect(not now.intersects(claim_rect_now), "the reaction does not cover the claim")
		var tip := talker.bubble.tail.global_position
		expect(tip.x >= talker.portrait.get_global_rect().position.x and tip.x <= talker.portrait.get_global_rect().end.x, "its tail points at its own player")
		expect(now.position.y >= scene.seats_layer.global_position.y, "reaction clears the header")
		expect(claim_rect_now.end.y + claimant.bubble.tail_length <= claimant.portrait.get_global_rect().position.y, "claim clears the portrait")
	# The claim goes away: the reaction is back at its own place.
	claimant.set_say("")
	await tree.create_timer(0.1).timeout
	expect(talker.bubble.visible and talker.bubble.position.y == 0.0 and is_equal_approx(talker.bubble.tail.scale.y, 1.0), "without a claim the reaction stays put")
	# The claim is back, then the reaction runs out: the claim is untouched, the reaction is gone.
	claimant.set_say(Cards.shout(11, 3))
	await tree.create_timer(2.6).timeout
	expect(claimant.bubble.visible and claimant.bubble.position.y == 0.0, "the claim stays after the reaction ends")
	expect(not talker.bubble.visible, "the reaction is gone")
	viewport.size = Vector2i(390, 844)
	viewport.size_2d_override = Vector2i(720, 1558)
	await tree.create_timer(0.3).timeout
	expect(claimant.bubble.visible and claimant.bubble.position.y == 0.0, "a resize keeps the claim")
	claimant.set_say("")
	var left: TableSeat = seats[1]
	var neighbour: TableSeat = seats[2]
	neighbour.set_say(Cards.shout(11, 3))
	scene._show_bubble(1, "Проверяй, не бойся", null)
	await tree.create_timer(0.3).timeout
	expect(left.bubble.visible and neighbour.bubble.visible, "both bubbles survive on the left after resize")
	expect(not left.bubble.get_global_rect().intersects(neighbour.bubble.get_global_rect()), "left reaction clears the claim")
	scene.deinit()
	viewport.queue_free()
	await tree.process_frame


## The table explains nothing in words: no tooltips anywhere; a four shows only marks (its cards and
## the «−1»).
func test_no_text_hints_on_the_table() -> void:
	var scene := await _open()
	for node: Node in scene.find_children("*", "Control", true, false):
		if scene.get_node("Layout").is_ancestor_of(node):
			expect_eq((node as Control).tooltip_text, "", "no tooltip on " + str(scene.get_path_to(node)))
	expect(scene.four_burst.find_children("*", "Label", true, false).all(func(label: Node) -> bool:
		return scene.four_burst.fan.is_ancestor_of(label) or (label as Label).text.length() <= 2), "a four shows marks, no words")
	await _close(scene)


## Every card of the fan sits inside the packet area and keeps a strip of its rim to hit: the turn
## between neighbours of one row times their reach from the pivot.
func _expect_packet_fits(trick: TrickView, count: int, what: String) -> void:
	var area := trick.get_global_rect().grow(4.0)
	var backs := trick.backs.get_children()
	expect_eq(backs.size(), count, what + ": every card of the packet is on the cloth")
	var inside := backs.all(func(back: Node) -> bool: return area.encloses(TableMotion.card_rect(back as Control)))
	expect(inside, what + ": the fan stays inside the packet area")
	var narrowest := INF
	for i in range(1, backs.size()):
		var a := backs[i - 1] as Control
		var b := backs[i] as Control
		if is_equal_approx(a.pivot_offset.y, b.pivot_offset.y):
			narrowest = minf(narrowest, absf(b.rotation - a.rotation) * b.pivot_offset.y * b.scale.y)
	if backs.size() > 1:
		expect(narrowest >= MIN_RIM_PX, what + ": each card keeps a strip of its rim to tap (%.0f px)" % narrowest)


func test_big_packet_shows_every_card() -> void:
	var scene := await _open()
	var trick := scene.trick as TrickView
	for packet in [5, 9, 16, 30, 39]:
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


func test_last_cards_force_a_check() -> void:
	var scene := await _open()
	var masha: TableSeat = (scene.get("_seat_nodes") as Dictionary)[3]
	var next: Dictionary = scene.demo_view.data.duplicate(true)
	next["seats"][3]["cards"] = 0
	next["deal"]["last"] = 3
	next["deal"]["actor"] = 0
	next["deal"]["packet"] = 2
	next["deal"]["pile"] = 13
	next["deal"]["mandatory"] = true
	scene.match_events.ev_view.emit(next, [
		{"t": "play", "seat": 3, "count": 2, "rank": 11},
		{"t": "turn", "seat": 3, "to": 0},
	])
	await _wait_idle(scene)
	expect_eq(masha.hand_stack.count, 0, "the stack is empty")
	expect(not (scene.transfer_button as Button).visible, "no transfer after the last cards")
	expect_eq(scene.trick.backs.get_child_count(), 2, "the last packet waits to be checked")
	await _close(scene)


func test_last_cards_light_is_soft_white_and_leaves() -> void:
	var scene := await _open()
	var trick := scene.trick as TrickView
	var view: Dictionary = scene.demo_view.data.duplicate(true)
	view["deal"]["packet"] = 2
	view["deal"]["pile"] = 6
	view["deal"]["last"] = 1
	scene.match_events.ev_view.emit(view, [])
	await tree.process_frame
	var backs := trick.backs.get_children()
	var rotations: Array = backs.map(func(b: Node) -> float: return (b as Control).rotation)
	var sizes: Array = backs.map(func(b: Node) -> Vector2: return (b as Control).scale)
	trick.alarm_packet()
	await tree.create_timer(trick.last_rise_sec).timeout
	expect(trick.last_light.visible and trick.last_light.self_modulate.a > 0.1, "the light stands behind the fan")
	expect_eq(trick.last_light.tint(), Color.WHITE, "neutral white, not the loss red")
	for i in backs.size():
		var back := backs[i] as Control
		expect_eq(back.modulate, Color.WHITE, "card %d is not tinted" % i)
		expect_eq(back.rotation, rotations[i], "card %d does not rock" % i)
		expect_eq(back.scale, sizes[i], "card %d keeps its size" % i)
	await trick.ev_last_light_done
	expect(not trick.last_light.visible and is_zero_approx(trick.last_light.self_modulate.a), "the light is gone after it")
	# A new packet landing or a check cuts it short and releases whoever waits for it.
	trick.alarm_packet()
	await tree.process_frame
	trick.prepare_landing(2)
	expect(not trick.last_light.visible, "a new packet clears the light")
	trick.alarm_packet()
	await tree.process_frame
	trick.show_check({"card": 3, "count": 2, "pick": 0, "rank": 1}, 0)
	expect(not trick.last_light.visible, "a check clears the light")
	await _close(scene)


func test_last_cards_count_glow_keeps_text() -> void:
	var scene := await _open()
	var masha: TableSeat = (scene.get("_seat_nodes") as Dictionary)[3]
	masha.show_counts(0, 2)
	masha.glow_count(0.2)
	await tree.create_timer(0.09).timeout
	expect(masha.info_label.self_modulate.r > 1.0, "the zero count brightens")
	expect_eq(masha.info_label.text, "0", "the text is unchanged")
	expect_eq(masha.minus_label.text, "−2", "the penalty stays as it was")
	await tree.create_timer(0.2).timeout
	expect_eq(masha.info_label.self_modulate, Color.WHITE, "the count returns to normal")
	masha.glow_count(0.4)
	masha.show_counts(0, 2)
	expect_eq(masha.info_label.self_modulate, Color.WHITE, "a new count view ends the glow")
	await _close(scene)


func test_player_out_greys_out() -> void:
	var scene := await _open()
	var masha: TableSeat = (scene.get("_seat_nodes") as Dictionary)[3]
	masha.show_counts(0, 1)
	var next: Dictionary = scene.demo_view.data.duplicate(true)
	next["seats"][3]["cards"] = 0
	next["seats"][3]["out"] = true
	next["seats"][3]["minus"] = [4]
	scene.match_events.ev_view.emit(next, [{"t": "out", "seat": 3, "count": 1}])
	await _wait_idle(scene)
	expect_eq(masha.status_label.text, masha.exit_text(), "exit mark stays separate from counts")
	await tree.create_timer(masha.exit_glint_sec + masha.exit_fade_sec + 0.05).timeout
	expect_eq(masha.portrait.modulate, masha.gone_tint, "the portrait greys out")
	await _close(scene)
