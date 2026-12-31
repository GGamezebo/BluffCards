extends TestCase

## Lobby tables: quick games on 4 or 6 seats and tournaments on 6 seats ask the server for that table size;
## prizes and the paid club come from the server catalog in PlayerProfile.

var _requests: Array = []


func _open(size := Vector2i(720, 1280)) -> Node:
	var viewport := SubViewport.new()
	viewport.size = size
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
	expect_eq(six.prize_label.text, "40", "prize from the catalog")
	six.play_button.pressed.emit()
	expect_eq(_requests, [["quick", 6, 0]], "quick 6 asks the server for six seats")
	expect(not scene.get_node("Column/Frame/Windows/Home/Scroll/Box/Hero").has_node("Signs"), "friends and leaders live only in the dock")
	await _close(scene)


func test_tournament_halls() -> void:
	var scene := await _open()
	var t: TournamentsWindow = scene.tournaments_window
	scene.window_stack.open_stacked_window(t)
	var profile := PlayerProfile.new()
	profile.apply({"balance": 1000, "tournament_rewards": [{"fee": 100, "places": [
		{"net":200,"prestige":12}, {"net":80,"prestige":6}, {"net":20,"prestige":3},
		{"net":-100,"prestige":0}, {"net":-100,"prestige":0}, {"net":-100,"prestige":0}]}]})
	t.setup(profile)
	t.play.pressed.emit()
	expect_eq(_requests, [["series",6,0]], "free cup")
	expect(not scene.app_bar.visible, "the tournament hall owns its header")
	var fabrics: Array[Color] = []
	var pictures: Array = []
	for i in 6:
		t.choices.get_child(i).pressed.emit()
		expect(t.art.texture != null and not pictures.has(t.art.texture), "distinct hall")
		pictures.append(t.art.texture)
		expect(not fabrics.has(t.felt.self_modulate), "hall has a distinct cloth")
		fabrics.append(t.felt.self_modulate)
		expect_eq(t.play.disabled, i > 2, "balance gates entry")
	t.choices.get_child(1).pressed.emit()
	expect(t.results.visible, "net preview")
	expect_eq(t.results.get_child(7).text, "+80", "entry already deducted")
	expect_eq(t.results.get_child(8).text, "+6", "prestige")
	expect_eq(t.results.get_child(13).text, "−100", "lost fee")
	expect(not t.summary.visible, "bank stays out of the standings")
	t.info.pressed.emit()
	expect("Баланс" in t.hint.text, "balance is accessible from the hall")
	expect(t.hint.visible and "600" in t.hint.text, "info shows the six entry fees")
	t.choices.get_child(0).pressed.emit()
	expect(not t.hint.visible and t.summary.visible, "switch closes the hint and keeps the fallback prize")
	t.choices.get_child(1).pressed.emit()
	t.setup(profile)
	expect_eq(t.art.texture, pictures[1], "keeps selected hall")
	await _close(scene)


func test_hall_layout() -> void:
	for size in [Vector2i(640,1136),Vector2i(720,1280),Vector2i(2275,1280)]:
		var scene := await _open(size)
		var t: TournamentsWindow = scene.tournaments_window
		scene.window_stack.open_stacked_window(t)
		t.choices.get_child(5).pressed.emit()
		for i in 5:
			await tree.process_frame
		expect_eq(swipe_blockers(t.scroll), [] as Array[String], "scroll reaches action")
		expect(t.choices.size.x <= t.scroll.size.x, "fees fit")
		expect(t.art.size.x > 0 and t.art.size.x <= t.scroll.size.x, "picture fits")
		expect(t.title.size.x <= t.scroll.size.x, "title fits")
		await _close(scene)


func test_cups_atlas_regions_are_inside_and_unique() -> void:
	var set_res := load("res://src/game/scenes/lobby/cup/cup_looks.tres") as CupLookSet
	expect(set_res != null, "cup looks set loads")
	var expected: Array[Rect2] = [
		Rect2(17, 105, 495, 377), Rect2(544, 4, 448, 478), Rect2(1020, 28, 504, 454),
		Rect2(34, 484, 456, 531), Rect2(544, 484, 450, 531)]
	var names: Array[String] = ["bronze", "silver", "gold", "platinum", "crown"]
	expect_eq(set_res.looks.size(), 5, "five cup looks")
	var path := "res://assets/art/noir/cups/club_awards.webp"
	var regions: Array[Rect2] = []
	for i in set_res.looks.size():
		var atlas_tex := set_res.looks[i].texture as AtlasTexture
		expect(atlas_tex != null, "%s uses an AtlasTexture" % names[i])
		if atlas_tex == null:
			continue
		expect(atlas_tex.atlas != null and atlas_tex.atlas.resource_path == path, "%s atlas is club_awards.webp" % names[i])
		expect(atlas_tex.filter_clip, "%s clips by filter (no bleed from neighbours)" % names[i])
		expect_eq(atlas_tex.region, expected[i], "%s region" % names[i])
		var size := Vector2(1536, 1024)
		if atlas_tex.atlas != null:
			expect_eq(atlas_tex.atlas.get_size(), size, "atlas image is 1536x1024")
			size = atlas_tex.atlas.get_size()
		var r := atlas_tex.region
		expect(r.position.x >= 0.0 and r.position.y >= 0.0 and r.end.x <= size.x and r.end.y <= size.y,
			"%s region lies inside the image" % names[i])
		regions.append(r)
	for a in regions.size():
		for b in range(a + 1, regions.size()):
			expect(regions[a] != regions[b], "regions %s and %s differ" % [names[a], names[b]])
			expect(regions[a].intersection(regions[b]).get_area() == 0.0,
				"regions %s and %s do not overlap" % [names[a], names[b]])


func test_fee_modal_cancel_and_confirm() -> void:
	var scene := await _open()
	var tournaments: TournamentsWindow = scene.tournaments_window
	var profile := PlayerProfile.new()
	profile.balance = 1000
	tournaments.setup(profile)
	scene.profile.balance = 1000
	tournaments.choices.get_child(1).pressed.emit()
	var row := tournaments.play
	_requests.clear()
	row.pressed.emit()
	expect(scene.fee_dialog.visible, "the fee modal opens")
	scene.fee_dialog.ev_secondary.emit()
	expect(not scene.fee_dialog.visible, "cancel closes the modal")
	expect(_requests.is_empty(), "cancel sends no table request")
	expect_eq(scene.profile.balance, 1000, "cancel keeps the balance")

	row.pressed.emit()
	scene.fee_dialog.ev_primary.emit()
	expect(not scene.fee_dialog.visible, "confirm closes the modal")
	expect_eq(_requests.size(), 1, "confirm asks for exactly one paid table")
	expect_eq(_requests[0][0], "series", "confirm searches a series table")
	expect_eq(_requests[0][2], 100, "confirm sends the cup's fee")
	expect_eq(scene.profile.balance, 1000, "the client does not deduct; the server charges the fee")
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
