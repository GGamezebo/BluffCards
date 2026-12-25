extends TestCase

## Lobby tables: «Быстрая игра» and «Турниры» on 4 or 6 seats ask the server for that table size;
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


func test_tournaments_free_and_paid_sizes() -> void:
	var scene := await _open()
	var tournaments: TournamentsWindow = scene.tournaments_window
	scene.get_node("Column/Frame/Windows/Home/Scroll/Box/Tournaments/Door").pressed.emit()
	expect(tournaments.visible, "the gold door opens «Турниры»")
	var four: TableCard = tournaments.free_cards[0]
	expect_eq(four.prize_label.text, "120", "free series prize from the catalog")
	four.play_button.pressed.emit()
	expect_eq(_requests, [["series", 4, 0]], "free tournament on four seats")

	expect_eq(tournaments.paid_seats(), 6, "paid club starts on the six-seat table")
	var row := tournaments.list.get_child(0) as CupRow
	expect_eq([row.name_label.text, row.bank_label.text, row.bank_caption.text],
		["Бронза", "600", "банк · 6 мест"], "six-seat bank is six fees")
	expect_eq(row.entry_label.text, "Взнос 100", "entry cost on the row")
	expect_eq(tournaments.list.get_child_count(), 5, "one trophy per catalog fee")
	tournaments.seats_tabs.row.get_child(0).pressed.emit()
	await tree.process_frame
	expect_eq(tournaments.paid_seats(), 4, "seats switch picks the four-seat table")
	row = tournaments.list.get_child(0) as CupRow
	expect_eq([row.bank_label.text, row.bank_caption.text], ["400", "банк · 4 места"], "four-seat bank is four fees")
	expect(tournaments.note_label.text.contains("70\u00a0%"), "four-seat shares in the note")

	_requests.clear()
	row.pressed.emit()
	expect(scene.fee_dialog.visible, "entry fee asks for confirmation")
	scene.fee_dialog.ev_primary.emit()
	expect_eq(_requests, [["series", 4, 100]], "paid tournament keeps the picked size")
	await _close(scene)


func test_trophy_rows_states_and_catalog() -> void:
	var scene := await _open()
	var tournaments: TournamentsWindow = scene.tournaments_window
	var profile := PlayerProfile.new()
	profile.balance = 1000
	tournaments.setup(profile)
	var rows: Array = tournaments.list.get_children()
	expect_eq([rows[0].disabled, rows[1].disabled, rows[2].disabled], [false, false, true], "only affordable fees are open")
	expect(rows[1].go_button.visible and not rows[1].lack_label.visible, "open row invites with the gold plate")
	expect(rows[2].lack_label.visible and not rows[2].go_button.visible, "a closed row has no plate to press")
	expect_eq(rows[2].lack_label.text, "Не хватает\n1 500", "next row shows the exact chip shortfall")
	expect(rows[2].progress.visible and absf(rows[2].progress.value - 0.4) < 0.001, "next row has the progress bar")
	expect(not rows[1].progress.visible and not rows[3].progress.visible, "only the next trophy has a bar")
	expect_eq(rows[4].lack_label.text, "Не хватает\n49 000", "far rows keep an accurate shortfall")

	profile.fees = [50, 200, 900] as Array[int]
	profile.balance = 200
	tournaments.setup(profile)
	rows = tournaments.list.get_children()
	expect_eq(rows.size(), 3, "rows follow the catalog fees")
	expect_eq([rows[0].name_label.text, rows[1].name_label.text, rows[2].name_label.text],
		["Бронза", "Золото", "Корона"], "looks spread over any number of fees")
	expect(rows[2].disabled and rows[2].progress.visible, "dearest unaffordable row is next")
	rows[1].pressed.emit()
	expect(scene.fee_dialog.visible, "tapping an open trophy asks for confirmation")
	await _close(scene)


func test_five_distinct_trophy_textures() -> void:
	var scene := await _open()
	var tournaments: TournamentsWindow = scene.tournaments_window
	var profile := PlayerProfile.new()
	tournaments.setup(profile)
	var rows: Array = tournaments.list.get_children()
	expect_eq(rows.size(), 5, "one trophy row per catalog fee")
	var seen: Array = []
	for row in rows:
		var tex: Texture2D = (row as CupRow).trophy.texture
		expect(tex != null, "every tier has a trophy texture")
		expect(not seen.has(tex), "no two tiers share a trophy texture")
		seen.append(tex)
	expect_eq(seen.size(), 5, "five different trophies")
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


func test_cup_row_texts_are_not_cut_off() -> void:
	var scene := await _open()
	var tournaments: TournamentsWindow = scene.tournaments_window
	scene.get_node("Column/Frame/Windows/Home/Scroll/Box/Tournaments/Door").pressed.emit()
	var profile := PlayerProfile.new()
	profile.balance = 1000
	tournaments.setup(profile)
	await tree.process_frame
	await tree.process_frame
	for row in tournaments.list.get_children():
		var cup := row as CupRow
		var rect := cup.get_global_rect()
		var parts: Array[Control] = [cup.go_button if cup.go_button.visible else cup.lack_label,
			cup.entry_label, cup.bank_label, cup.bank_caption, cup.name_label]
		for part in parts:
			expect(part.size.x > 0.0 and part.size.x >= part.get_minimum_size().x - 0.5,
				"%s of «%s» keeps its full width" % [part.name, cup.name_label.text])
			expect(rect.encloses(part.get_global_rect()), "%s of «%s» stays inside the row" % [part.name, cup.name_label.text])
		expect(cup.bank_label.get_global_rect().end.x <= cup.entry_label.get_global_rect().position.x,
			"the bank of «%s» does not run into the fee" % cup.name_label.text)
	await _close(scene)


## Controls under a scroll that would swallow a finger swipe (`mouse_filter` Stop).
func _blockers(scroll: ScrollContainer) -> Array[String]:
	var out: Array[String] = []
	for node in scroll.get_child(0).find_children("*", "Control", true, false):
		var control := node as Control
		if control.is_visible_in_tree() and control.mouse_filter == Control.MOUSE_FILTER_STOP:
			out.append(str(scroll.get_path_to(control)))
	return out


func test_nothing_in_the_scrolls_swallows_a_swipe() -> void:
	var scene := await _open()
	expect_eq(_blockers(scene.home_window.get_node("Scroll")), [] as Array[String], "the home page passes swipes on")
	var tournaments: TournamentsWindow = scene.tournaments_window
	scene.window_stack.open_stacked_window(tournaments)
	await tree.process_frame
	expect_eq(_blockers(tournaments.scroll), [] as Array[String], "«Турниры» passes swipes on")
	for card in tournaments.free_cards:
		expect_eq(card.play_button.mouse_filter, Control.MOUSE_FILTER_PASS, "«Играть» still takes a tap")
	for option in tournaments.seats_tabs.row.get_children():
		expect_eq((option as Control).mouse_filter, Control.MOUSE_FILTER_PASS, "the seats switch still takes a tap")
	for row in tournaments.list.get_children():
		expect_eq((row as CupRow).mouse_filter, Control.MOUSE_FILTER_PASS, "a trophy row still takes a tap")
		expect_eq((row as CupRow).go_button.mouse_filter, Control.MOUSE_FILTER_IGNORE, "the gold plate leaves the tap to the row")
	await _close(scene)


## One finger on `control`, moved by `travel` px down the screen (0 = a tap): the touch events and the
## mouse events the engine emulates from them on a phone.
func _finger(control: Control, travel: float) -> void:
	var viewport := control.get_viewport()
	var at := control.get_global_rect().get_center()
	_touch(viewport, at, true)
	await tree.process_frame
	var steps := 8
	for i in (steps if travel != 0.0 else 0):
		var by := Vector2(0.0, travel / steps)
		at += by
		var drag := InputEventScreenDrag.new()
		drag.position = at
		drag.relative = by
		viewport.push_input(drag, true)
		var motion := InputEventMouseMotion.new()
		motion.device = InputEvent.DEVICE_ID_EMULATION
		motion.button_mask = MOUSE_BUTTON_MASK_LEFT
		motion.position = at
		motion.relative = by
		viewport.push_input(motion, true)
		await tree.process_frame
	_touch(viewport, at, false)
	await tree.process_frame


func _touch(viewport: Viewport, at: Vector2, pressed: bool) -> void:
	var touch := InputEventScreenTouch.new()
	touch.position = at
	touch.pressed = pressed
	viewport.push_input(touch, true)
	var button := InputEventMouseButton.new()
	button.device = InputEvent.DEVICE_ID_EMULATION
	button.button_index = MOUSE_BUTTON_LEFT
	button.button_mask = MOUSE_BUTTON_MASK_LEFT if pressed else 0
	button.position = at
	button.pressed = pressed
	viewport.push_input(button, true)


func test_swipe_scrolls_and_tap_presses() -> void:
	var scene := await _open()
	var tournaments: TournamentsWindow = scene.tournaments_window
	scene.window_stack.open_stacked_window(tournaments)
	await tree.process_frame
	await tree.process_frame
	var starts: Dictionary = {
		"an open trophy": tournaments.list.get_child(0),
		"a free table": tournaments.free_cards[0].title_label,
		"«Играть»": tournaments.free_cards[0].play_button,
		"the seats switch": tournaments.seats_tabs.row.get_child(0),
	}
	for title: String in starts:
		tournaments.scroll.scroll_vertical = 0
		await tree.process_frame
		await _finger(starts[title], -160.0)
		expect(tournaments.scroll.scroll_vertical > 0, "a swipe from %s scrolls the page" % title)
		expect(not scene.fee_dialog.visible and _requests.is_empty() and tournaments.paid_seats() == 6,
			"a swipe from %s presses nothing" % title)
	var locked := tournaments.list.get_child(4) as CupRow
	expect(locked.disabled, "the dearest trophy is closed to this player")
	tournaments.scroll.scroll_vertical = 100000
	await tree.process_frame
	await tree.process_frame
	var before := tournaments.scroll.scroll_vertical
	await _finger(locked, 160.0)
	expect(tournaments.scroll.scroll_vertical < before, "a swipe from a closed trophy scrolls the page")

	tournaments.scroll.scroll_vertical = 0
	await tree.process_frame
	await tree.process_frame
	await _finger(tournaments.list.get_child(0), 0.0)
	expect(scene.fee_dialog.visible, "a tap on an open trophy asks for confirmation")
	scene.fee_dialog.close()
	await _finger(tournaments.free_cards[0].play_button, 0.0)
	expect_eq(_requests, [["series", 4, 0]], "a tap on «Играть» asks for one table")
	await _close(scene)


func test_rows_and_scroll_survive_updates() -> void:
	var scene := await _open()
	var tournaments: TournamentsWindow = scene.tournaments_window
	scene.window_stack.open_stacked_window(tournaments)
	var profile := PlayerProfile.new()
	profile.balance = 1000
	tournaments.setup(profile)
	await tree.process_frame
	await tree.process_frame
	var rows := tournaments.list.get_children()
	tournaments.scroll.scroll_vertical = 200
	profile.balance = 3000
	tournaments.setup(profile)
	await tree.process_frame
	await tree.process_frame
	expect_eq(tournaments.list.get_children(), rows, "a profile update repaints the same rows")
	expect(not (rows[2] as CupRow).disabled, "the repainted row opens with the new balance")
	expect_eq(tournaments.scroll.scroll_vertical, 200, "a profile update keeps the scroll position")
	tournaments.seats_tabs.row.get_child(0).pressed.emit()
	await tree.process_frame
	await tree.process_frame
	expect_eq(tournaments.paid_seats(), 4, "four seats picked")
	expect_eq(tournaments.list.get_children(), rows, "the seats switch repaints the same rows")
	expect_eq(tournaments.scroll.scroll_vertical, 200, "the seats switch keeps the scroll position")
	var picked: Array = []
	tournaments.ev_fee_chosen.connect(func(fee: int, seats: int) -> void: picked.append([fee, seats]))
	(rows[1] as CupRow).pressed.emit()
	expect_eq(picked, [[500, 4]], "a reused row asks once, for its fee and the picked seats")
	scene.window_stack.close_stacked_window()
	scene.window_stack.open_stacked_window(tournaments)
	expect_eq(tournaments.scroll.scroll_vertical, 0, "the window opens from the top")
	await _close(scene)


func test_trophies_use_the_width() -> void:
	for wide in [false, true]:
		var scene := await _open(Vector2i(2275, 1280) if wide else Vector2i(720, 1280))
		var tournaments: TournamentsWindow = scene.tournaments_window
		scene.window_stack.open_stacked_window(tournaments)
		for i in 3:
			await tree.process_frame
		var rows := tournaments.list.get_children()
		var first := (rows[0] as Control).get_global_rect()
		var second := (rows[1] as Control).get_global_rect()
		expect_eq(is_equal_approx(first.position.y, second.position.y), wide, "two trophies side by side only on a wide screen")
		var column := tournaments.list.get_global_rect()
		for row in rows:
			var rect := (row as Control).get_global_rect()
			expect(column.grow(0.5).encloses(rect), "every trophy stays inside the list")
		if not wide:
			expect(first.size.x >= column.size.x - 0.5, "one column fills the phone's width")
		tournaments.scroll.scroll_vertical = 100000
		await tree.process_frame
		await tree.process_frame
		expect((rows.back() as Control).get_global_rect().end.y < tournaments.scroll.get_global_rect().end.y,
			"the last trophy is fully reachable")
		await _close(scene)


func test_fee_modal_cancel_and_confirm() -> void:
	var scene := await _open()
	var tournaments: TournamentsWindow = scene.tournaments_window
	var profile := PlayerProfile.new()
	profile.balance = 1000
	tournaments.setup(profile)
	scene.profile.balance = 1000
	var row := tournaments.list.get_child(0) as CupRow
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
