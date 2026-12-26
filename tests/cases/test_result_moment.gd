extends TestCase

## «Момент партии» under the result: order of the packet, one lit card, names, the reveal shown once,
## no block without a moment, buttons free at once.


func _open(data: Dictionary, size: Vector2i) -> Array:
	var viewport := SubViewport.new()
	viewport.size = size
	tree.root.add_child(viewport)
	var scene: Node = load("res://src/game/scenes/result/result.tscn").instantiate()
	scene.match_events = MatchEvents.new()
	scene.demo_view = TableView.new()
	scene.demo_view.data = data
	scene.table_view = TableView.new()
	viewport.add_child(scene)
	scene.initialize(scene._default_data())
	return [viewport, scene]


func _close(opened: Array) -> void:
	(opened[1] as Node).deinit()
	(opened[0] as Node).queue_free()
	await tree.process_frame


func _demo() -> Dictionary:
	var scene: Node = load("res://src/game/scenes/result/result.tscn").instantiate()
	var data: Dictionary = scene.demo_view.data.duplicate(true)
	scene.free()
	return data


func test_moment_shows_packet_in_order_with_one_lit_card() -> void:
	var opened := _open(_demo(), Vector2i(720, 1280))
	var scene: Node = opened[1]
	var block: MomentBlock = scene.moment_block
	expect(block.visible, "the demo result carries a moment")
	var cards := block.fan.get_children()
	expect_eq(cards.map(func(c: Node) -> int: return (c.get_node("Face") as CardFace).card), [21, 45, 31], "the packet keeps its order")
	expect_eq(cards.filter(func(c: Node) -> bool: return c.get_node("Glow").visible).size(), 1, "one lit card")
	expect(cards[1].get_node("Glow").visible and cards[1].get_node("Lens").visible, "the checked card is lit under the magnifier")
	expect_eq(cards[1].modulate.a, 1.0, "the checked card is there at once")
	expect(cards[0].get_node("Back").visible, "the others start face down")
	expect_eq(block.claim_label.text, "К × 3", "claim: rank of the deck, count of the packet")
	expect_eq(block.author_name.text, "Вы", "my own seat is «Вы»")
	expect_eq(block.checker_name.text, "Маша", "the checker by name")
	expect_eq(block.count_label.text, "12", "the taken pile")
	expect(not scene.again_button.disabled and not scene.home_button.disabled, "buttons at once")
	var scroll := block.watch_window as ScrollContainer
	scroll.scroll_vertical = 100000
	await tree.create_timer(0.8).timeout
	expect(not cards[0].get_node("Back").visible and cards[0].get_node("Face").visible, "the others opened")
	scene.match_events.ev_view.emit(scene.table_view.data, [])
	await tree.process_frame
	expect(block.fan.get_child(0) == cards[0], "a repeated view does not restart the show")
	await _close(opened)


func test_no_moment_no_block_and_long_packet_scrolls_to_the_checked_card() -> void:
	var data := _demo()
	data.result.erase("moment")
	var opened := _open(data, Vector2i(640, 1136))
	var scene: Node = opened[1]
	expect(not scene.moment_block.visible, "an old server or no episode: no block")
	var long := data.duplicate(true)
	long.seats[3].name = "Константин Длинноимённый"
	long.result["moment"] = {"author": 3, "checker": 1, "pick": 9, "rank": 4, "taken": 26, "packet": [0, 4, 8, 12, 20, 24, 28, 32, 36, 17, 40]}
	scene.table_view.set_view(long)
	scene.match_events.ev_view.emit(long, [])
	for i in 6:
		await tree.process_frame
	var block: MomentBlock = scene.moment_block
	expect(block.visible, "the moment appears with the final view")
	expect_eq(block.fan.get_child_count(), 11, "every card of a long packet")
	expect(block.fan_scroll.custom_minimum_size.x <= block.max_fan_width, "a long packet scrolls instead of widening the screen")
	expect(block.fan_scroll.scroll_horizontal > 0, "the window scrolls to the checked card")
	expect(block.author_name.clip_text, "a long name is cut, not spread")
	expect(block.get_global_rect().size.x <= 664.0, "no horizontal overflow")
	await _close(opened)


## A finger anywhere on the page scrolls it and presses nothing; a tap still works.
func test_swipe_scrolls_the_result_from_any_place() -> void:
	var opened := _open(_demo(), Vector2i(640, 1136))
	var scene: Node = opened[1]
	var intents: Array = []
	scene.match_events.ev_intent.connect(func(op: int, _payload: Dictionary) -> void: intents.append(op))
	for i in 4:
		await tree.process_frame
	var scroll := scene.get_node("Column/Frame/Paper/Scroll") as ScrollContainer
	expect_eq(swipe_blockers(scroll), [] as Array[String], "nothing on the page swallows a swipe")
	var bar := scroll.get_v_scroll_bar()
	expect(bar.max_value > bar.page, "the short phone has something to scroll")
	var rows: VBoxContainer = scene.places_box
	var strip := rows.get_child(1).get_node("Body/PersonalStats")
	var starts: Dictionary = {
		"the winner": scene.winner_names,
		"a player's row": rows.get_child(0).get_node("Body/Cells/Name"),
		"«Уважение»": rows.get_child(0).get_node("Body/Cells/Respect/Button"),
		"a number of mine": strip.counters[1],
	}
	for title: String in starts:
		scroll.scroll_vertical = 0
		await tree.process_frame
		await finger(starts[title], -160.0)
		expect(scroll.scroll_vertical > 0, "a swipe from %s scrolls the page" % title)
		expect(intents.is_empty() and not strip.hint.visible, "a swipe from %s presses nothing" % title)
	for title: String in ["the author", "the cards"]:
		scroll.scroll_vertical = 100000
		await tree.process_frame
		await tree.process_frame
		var before := scroll.scroll_vertical
		await finger(scene.moment_block.author_face if title == "the author" else scene.moment_block.fan_scroll, 160.0)
		expect(scroll.scroll_vertical < before, "a swipe from %s of the moment scrolls the page" % title)
	scroll.scroll_vertical = 0
	await tree.process_frame
	await tree.process_frame
	await finger(strip.counters[1], 0.0)
	expect(strip.hint.visible, "a tap on a number explains it")
	await finger(rows.get_child(0).get_node("Body/Cells/Respect/Button"), 0.0)
	expect_eq(intents.size(), 1, "a tap on «Уважение» sends one")
	await _close(opened)


func test_long_packet_and_refresh_keep_the_page_scrolling() -> void:
	var data := _demo()
	data.result.moment.packet = [21, 45, 31, 5, 9, 13, 17, 25, 29]
	var opened := _open(data, Vector2i(640, 1136))
	var scene: Node = opened[1]
	for i in 4:
		await tree.process_frame
	var scroll := scene.get_node("Column/Frame/Paper/Scroll") as ScrollContainer
	var fan: ScrollContainer = scene.moment_block.fan_scroll
	expect(fan.get_h_scroll_bar().max_value > fan.get_h_scroll_bar().page, "the long packet scrolls sideways")
	scroll.scroll_vertical = 100000
	await tree.process_frame
	await tree.process_frame
	var bottom := scroll.scroll_vertical
	await finger(fan, 160.0)
	expect(scroll.scroll_vertical < bottom, "a vertical swipe over a long packet scrolls the page")
	# The page glides on after the finger is gone: stand still halfway first.
	var kept := -1
	while kept != scroll.scroll_vertical:
		kept = scroll.scroll_vertical
		await tree.create_timer(0.1).timeout
	kept = roundi((scroll.get_v_scroll_bar().max_value - scroll.get_v_scroll_bar().page) * 0.5)
	scroll.scroll_vertical = kept
	await tree.process_frame
	scene.match_events.ev_view.emit(scene.table_view.data, [])
	for i in 4:
		await tree.process_frame
	expect_eq(scroll.scroll_vertical, kept, "a refresh keeps the place on the page")
	await _close(opened)
