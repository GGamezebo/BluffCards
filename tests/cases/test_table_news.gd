extends TestCase

## Narrowest strip of a fan card's rim left to tap (39 cards on a 16:9 phone; the strip runs the
## whole visible length of the card, so the tap target is a long wedge).
const MIN_RIM_PX := 20.0

## The whole packet on the felt however big it is; «Блеф!», «Правда!», «Последние карты!» and
## «Без карт!» stamps.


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


func _wait_news(news: TableNews) -> void:
	var waited := 0.0
	while not news.visible and waited < 3.0:
		await tree.create_timer(0.05).timeout
		waited += 0.05


## `checker` opens `card` of the last packet (claimed kings, 11 cards on the felt).
func _check(scene: Node, view: Dictionary, card: int, truth: bool, checker: int, loser: int) -> void:
	var next := view.duplicate(true)
	next["deal"]["phase"] = "reveal"
	next["deal"]["reveal"] = {"card": card, "truth": truth, "checker": checker, "loser": loser, "count": 11, "rank": 11}
	scene.match_events.ev_view.emit(next, [{"t": "reveal", "seat": checker, "card": card, "truth": truth, "loser": loser, "count": 11, "rank": 11}])


## The opened card is face up before the stamp lands, and the stamp leaves it in sight.
func _expect_card_in_sight(scene: Node, news: TableNews, card: int) -> void:
	var trick := scene.trick as TrickView
	expect(trick.reveal_slot.visible and trick.reveal_card.card == card, "the opened card is on the felt")
	expect(trick.reveal_card.scale.is_equal_approx(Vector2.ONE), "the card has turned over before the stamp")
	expect(trick.backs.get_child_count() == 0, "the packet has left the slot")
	var placed := news.get_global_transform() * Rect2(news.stamp.position, news.stamp.size)
	expect(not placed.intersects(trick.reveal_rect_global()), "the stamp does not cover the opened card")


func test_bluff_is_stamped() -> void:
	var scene := await _open()
	var news := scene.table_news as TableNews
	# I check Маша's kings: a five opens.
	_check(scene, scene.demo_view.data, 21, false, 0, 3)
	await _wait_news(news)
	expect(news.visible, "a caught bluff is stamped on the felt")
	expect_eq(news.title_label.text, "Блеф!", "bluff stamp title")
	expect_eq(news.who_label.text, "Маша блефует: открыта семёрка", "the stamp names the bluffer and the opened card")
	expect_eq(news.note_label.text, "Стопку забирает Маша · 11 карт", "everybody reads who takes the pile")
	expect_eq(news.stamp.self_modulate, scene.bluff_color, "bluff colour")
	_expect_card_in_sight(scene, news, 21)
	await _wait_idle(scene)
	expect(not news.visible, "the stamp lifts off")
	expect(scene.trick.reveal_slot.visible, "the opened card waits for the pile to move")
	await _close(scene)


func test_truth_is_stamped() -> void:
	var scene := await _open()
	var news := scene.table_news as TableNews
	# My kings were the last packet; Ира checks and opens a king.
	var view: Dictionary = scene.demo_view.data.duplicate(true)
	view["deal"]["last"] = 0
	view["deal"]["actor"] = 1
	scene.match_events.ev_view.emit(view.duplicate(true), [])
	await tree.process_frame
	_check(scene, view, 46, true, 1, 1)
	await _wait_news(news)
	expect(news.visible, "a true claim is stamped on the felt")
	expect_eq(news.title_label.text, "Правда!", "truth stamp title")
	expect_eq(news.who_label.text, "Ваша заявка — правда: открыт король", "I read that my claim stood")
	expect_eq(news.note_label.text, "Стопку забирает проверявший — Ира · 11 карт", "the checker takes the pile")
	expect_eq(news.stamp.self_modulate, scene.truth_color, "truth colour")
	_expect_card_in_sight(scene, news, 46)
	await _wait_idle(scene)
	expect(not news.visible, "the stamp lifts off")
	await _close(scene)


func test_my_failed_check_names_me_as_taker() -> void:
	var scene := await _open()
	var news := scene.table_news as TableNews
	_check(scene, scene.demo_view.data, 45, true, 0, 0)
	await _wait_news(news)
	expect_eq(news.who_label.text, "Маша · правда: открыт король", "the claimant was honest")
	expect_eq(news.note_label.text, "Проверка не удалась — стопку забираете вы · 11 карт", "I take the pile after a wrong check")
	await _wait_idle(scene)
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


func test_last_cards_stamp_and_forced_check() -> void:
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
	var news := scene.table_news as TableNews
	var waited := 0.0
	while not news.visible and waited < 3.0:
		await tree.create_timer(0.05).timeout
		waited += 0.05
	expect(news.visible, "an emptied hand is stamped on the felt")
	expect_eq(news.title_label.text, "Последние карты!", "everybody reads why")
	expect(news.who_label.text.begins_with(masha.name_label.text), "the stamp names the player")
	expect_eq(news.note_label.text, "Ваш ход — только проверка", "I learn that I must check")
	await _wait_idle(scene)
	expect(not news.visible, "the stamp lifts off")
	expect_eq(masha.hand_stack.count, 0, "the stack is empty")
	expect(not (scene.transfer_button as Button).visible, "no transfer after the last cards")
	expect_eq(scene.trick.backs.get_child_count(), 2, "the last packet waits to be checked")
	await _close(scene)


func test_player_out_is_stamped_and_greys_out() -> void:
	var scene := await _open()
	var masha: TableSeat = (scene.get("_seat_nodes") as Dictionary)[3]
	masha.show_counts(0, 1)
	var next: Dictionary = scene.demo_view.data.duplicate(true)
	next["seats"][3]["cards"] = 0
	next["seats"][3]["out"] = true
	next["seats"][3]["minus"] = [4]
	scene.match_events.ev_view.emit(next, [{"t": "out", "seat": 3, "count": 1}])
	var news := scene.table_news as TableNews
	await tree.create_timer(0.3).timeout
	expect(news.visible, "leaving the deal is stamped for everybody")
	expect_eq(news.title_label.text, "Без карт!", "out stamp title")
	expect(news.who_label.text.ends_with("выходит из раздачи"), "the stamp says who leaves")
	expect_eq(news.note_label.text, "Минусы: 1", "their minuses are shown")
	await _wait_idle(scene)
	expect(not news.visible, "the stamp lifts off")
	expect_eq(masha.status_label.text, "вышел", "exit status stays separate from counts")
	expect(masha.box.modulate != Color.WHITE, "the seat greys out")
	await _close(scene)
