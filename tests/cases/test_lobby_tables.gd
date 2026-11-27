extends TestCase

## Lobby tables: «Быстрая игра» and «Турниры» on 4 or 6 seats ask the server for that table size;
## prizes and the paid club come from the server catalog in PlayerProfile.

var _requests: Array = []


func _open() -> Node:
	var viewport := SubViewport.new()
	viewport.size = Vector2i(720, 1280)
	tree.root.add_child(viewport)
	var scene: Node = load("res://src/game/scenes/lobby/lobby.tscn").instantiate()
	viewport.add_child(scene)
	scene.initialize(scene._default_data())
	_requests.clear()
	scene.online_events.ev_find_table.connect(_on_find_table)
	for i in 4:
		await tree.process_frame
	return scene


func _close(scene: Node) -> void:
	scene.online_events.ev_find_table.disconnect(_on_find_table)
	scene.deinit()
	scene.get_parent().queue_free()
	await tree.process_frame


func _on_find_table(mode: String, size: int, fee: int) -> void:
	_requests.append([mode, size, fee])


func test_home_quick_tables_send_their_size() -> void:
	var scene := await _open()
	var home: HomeWindow = scene.home_window
	expect_eq(home.quick_cards.size(), 2, "two one-deal tables on the home page")
	var six: TableCard = home.quick_cards[1]
	expect_eq([six.mode, six.seats], ["quick", 6], "second card is the six-seat quick table")
	expect_eq(six.prize_label.text, "Приз до 40 фишек", "prize from the catalog")
	six.play_button.pressed.emit()
	expect_eq(_requests, [["quick", 6, 0]], "quick 6 asks the server for six seats")
	expect(not scene.get_node("Column/Frame/Windows/Home/Scroll/Box/Hero").has_node("Signs"), "friends and leaders live only in the dock")
	await _close(scene)


func test_tournaments_free_and_paid_sizes() -> void:
	var scene := await _open()
	var tournaments: TournamentsWindow = scene.tournaments_window
	scene.get_node("Column/Frame/Windows/Home/Scroll/Box/Tournaments/Door").pressed.emit()
	expect(tournaments.visible, "the gold door opens «Турниры»")
	var four: TableCard = tournaments.free_cards[0]
	expect_eq(four.prize_label.text, "Победителю 120 фишек", "free series prize from the catalog")
	four.play_button.pressed.emit()
	expect_eq(_requests, [["series", 4, 0]], "free tournament on four seats")

	expect_eq(tournaments.paid_seats(), 6, "paid club starts on the six-seat table")
	var row := tournaments.list.get_child(0) as Tile
	expect_eq(row.subtitle, "Банк 600 фишек · 6 мест", "six-seat bank is six fees")
	tournaments.seats_tabs.get_child(0).pressed.emit()
	await tree.process_frame
	expect_eq(tournaments.paid_seats(), 4, "seats switch picks the four-seat table")
	row = tournaments.list.get_child(0) as Tile
	expect_eq(row.subtitle, "Банк 400 фишек · 4 места", "four-seat bank is four fees")
	expect(tournaments.note_label.text.contains("70 %"), "four-seat shares in the note")

	_requests.clear()
	row.pressed.emit()
	expect(scene.fee_dialog.visible, "entry fee asks for confirmation")
	scene.fee_dialog.ev_primary.emit()
	expect_eq(_requests, [["series", 4, 100]], "paid tournament keeps the picked size")
	await _close(scene)


func test_profile_catalog_and_wording() -> void:
	var profile := PlayerProfile.new()
	profile.apply({"balance": 50})
	expect_eq(profile.free_prize("series", 6), 180, "defaults match the server when the catalog is missing")
	profile.apply({"free_tables": [{"mode": "quick", "size": 4, "prize": 35}],
		"paid_tables": [{"size": 6, "shares": [50, 30, 20]}]})
	expect_eq(profile.free_prize("quick", 4), 35, "catalog from the server replaces defaults")
	expect_eq(profile.free_prize("quick", 6), 0, "unknown table has no prize")
	expect_eq(profile.paid_sizes(), [6] as Array[int], "paid seat counts from the catalog")
	expect_eq(Cards.shares_text(profile.paid_shares(6)), "1-е место 50 %, 2-е 30 %, 3-е 20 %", "shares wording")
	expect_eq([Cards.seats_word(4), Cards.seats_word(6), Cards.fees_word(4)], ["4 места", "6 мест", "4 взноса"], "plural forms")
