extends TestCase

## A confirmed exit from the deal (`out` event, not a zero hand, not surrender, not elimination):
## the opponent's portrait glints warmly and melts into the muted look, the plate swaps the dim zero
## for one exit mark, the own count lights softly before the watch dialog. A re-render is static, a
## new deal resets everything, and a run of exits costs no time.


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


func _open(view: Dictionary, screen: Vector2i = Vector2i(720, 1280)) -> Node:
	var viewport := SubViewport.new()
	viewport.size = screen
	# Match the project's canvas_items / expand scaling on physical phone screens.
	var scale := minf(screen.x / 720.0, screen.y / 1280.0)
	viewport.size_2d_override = Vector2i((Vector2(screen) / scale).round())
	viewport.size_2d_override_stretch = true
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


func _wait_idle(scene: Node, limit_sec: float = 8.0) -> void:
	var waited := 0.0
	while scene.get("_busy") and waited < limit_sec:
		await tree.create_timer(0.05).timeout
		waited += 0.05


func _seat_of(scene: Node, seat: int) -> TableSeat:
	return (scene.get("_seat_nodes") as Dictionary)[seat]


func _warm(color: Color) -> bool:
	return color.r > color.b + 0.05


## `seat` leaves the deal: no cards, an exit flag, the event.
func _exit_view(view: Dictionary, seat: int) -> Dictionary:
	var next := view.duplicate(true)
	next["seats"][seat]["cards"] = 0
	next["seats"][seat]["out"] = true
	return next


func test_exit_glints_then_melts_into_the_muted_look() -> void:
	var scene := await _open(_table_of(4))
	var masha := _seat_of(scene, 3)
	masha.show_out()
	await tree.create_timer(masha.exit_glint_sec + 0.03).timeout
	var peak := masha.portrait.modulate
	expect(peak.r > 1.0 and _warm(peak), "a short soft warm glint, no flash of another hue")
	await tree.create_timer(masha.exit_fade_sec * 0.5).timeout
	expect(masha.portrait.modulate.r < peak.r and masha.portrait.modulate.r > masha.gone_tint.r, "the portrait melts gradually")
	await tree.create_timer(masha.exit_fade_sec).timeout
	expect_eq(masha.portrait.modulate, masha.gone_tint, "calm muted portrait at the end")
	expect(masha.exit_fade_sec >= 0.3 and masha.exit_fade_sec <= 0.5, "the fade takes about 0.4 s")
	await _close(scene)


func test_exit_mark_replaces_zero_and_small_status() -> void:
	var scene := await _open(_table_of(4))
	var masha := _seat_of(scene, 3)
	masha.show_counts(0, 2)
	masha.show_out()
	expect(masha.exit_text() in ["✓ вышел", "вышел"], "check sign only when the font has it, else just the word")
	expect_eq(masha.status_label.text, masha.exit_text(), "one clear mark")
	expect(masha.status_label.visible, "the mark is shown")
	expect_eq(masha.status_label.theme_type_variation, &"NoirSeatExit", "clear cream-gold look, not the small dim status")
	expect(not masha.info_label.get_parent().visible, "the dim zero count does not duplicate the mark")
	expect(masha.minus_badge.visible and masha.minus_label.text == "−2", "penalties stay readable")
	expect(masha.name_label.text != "", "the name stays readable")
	await _close(scene)


func test_exit_without_the_glyph_says_just_the_word() -> void:
	var scene := await _open(_table_of(4))
	var masha := _seat_of(scene, 3)
	masha.exit_glyph = ""
	expect_eq(masha.exit_text(), "вышел", "a glyph the font lacks is dropped")
	masha.exit_glyph = ""
	expect_eq(masha.exit_text(), "вышел", "no glyph configured")
	await _close(scene)


func test_exit_event_animates_the_seat_once_and_a_rerender_is_static() -> void:
	var scene := await _open(_table_of(4))
	var masha := _seat_of(scene, 3)
	var view: Dictionary = scene.demo_view.data
	var next := _exit_view(view, 3)
	scene.match_events.ev_view.emit(next, [{"t": "out", "seat": 3, "count": 1}])
	await tree.create_timer(masha.exit_glint_sec + 0.03).timeout
	expect(masha.exit_shown() and masha.portrait.modulate.r > 1.0, "the event starts the glint")
	await _wait_idle(scene)
	await tree.create_timer(masha.exit_glint_sec + masha.exit_fade_sec + 0.05).timeout
	expect_eq(masha.portrait.modulate, masha.gone_tint, "settled")
	# The same exit shown again (another view, a second event): no new glint.
	masha.show_out()
	expect_eq(masha.portrait.modulate, masha.gone_tint, "an exit already shown does not replay")
	scene.match_events.ev_view.emit(next, [])
	await _wait_idle(scene)
	await tree.process_frame
	expect_eq(masha.portrait.modulate, masha.gone_tint, "a re-render lands straight in the muted look")
	expect(masha.exit_shown() and masha.status_label.text == masha.exit_text(), "and keeps the mark")
	var alone := _seat_of(scene, 1)
	expect_eq(alone.portrait.modulate, Color.WHITE, "other seats are untouched")
	expect_eq(masha.box.modulate, Color.WHITE, "the name and the plate stay fully readable")
	expect(not alone.exit_shown(), "no mark on others")
	await _close(scene)


func test_new_deal_resets_the_exit() -> void:
	var scene := await _open(_table_of(4))
	var masha := _seat_of(scene, 3)
	masha.show_out()
	await tree.create_timer(0.1).timeout
	masha.clear_out()
	expect(not masha.exit_shown(), "no exit")
	expect_eq(masha.portrait.modulate, Color.WHITE, "no tint")
	expect(not masha.status_label.visible, "no mark")
	expect(masha.info_label.get_parent().visible, "the count is back")
	await tree.create_timer(masha.exit_fade_sec + 0.2).timeout
	expect_eq(masha.portrait.modulate, Color.WHITE, "the old fade does not come back")
	# And through the table: the dealt view starts from live seats.
	var view: Dictionary = scene.demo_view.data
	scene.match_events.ev_view.emit(_exit_view(view, 3), [{"t": "out", "seat": 3, "count": 1}])
	await _wait_idle(scene)
	expect(masha.exit_shown(), "out again")
	var fresh := view.duplicate(true)
	fresh["deal_no"] = int(view.get("deal_no", 1)) + 1
	scene.match_events.ev_view.emit(fresh, [{"t": "deal", "seat": -1, "count": 0}])
	await _wait_idle(scene, 20.0)
	expect(not masha.exit_shown() and masha.portrait.modulate == Color.WHITE, "a new deal starts with a live seat")
	expect(masha.info_label.get_parent().visible, "with its count")
	await _close(scene)


func test_surrender_and_elimination_are_not_exits() -> void:
	var scene := await _open(_table_of(4))
	var masha := _seat_of(scene, 3)
	var info: Dictionary = (scene.demo_view.data["seats"][3] as Dictionary).duplicate(true)
	info["alive"] = false
	info["cards"] = 3
	masha.setup(info, "Маша", false, false, -1.0)
	expect_eq(masha.status_label.text, "сдался", "surrender keeps its word")
	expect(not masha.exit_shown() and masha.info_label.get_parent().visible, "no exit mark, the cards still count")
	expect_eq(masha.status_label.theme_type_variation, &"NoirSeatOut", "and its own look")
	info["cards"] = 0
	masha.setup(info, "Маша", false, false, -1.0)
	expect_eq(masha.status_label.text, "выбыл", "elimination keeps its word")
	expect(not masha.exit_shown(), "no exit mark")
	# A zero hand alone (the forced check is still to come) is not an exit.
	info["alive"] = true
	info["out"] = false
	masha.setup(info, "Маша", false, false, -1.0)
	expect(not masha.exit_shown() and not masha.status_label.visible, "an empty hand is not an exit")
	expect_eq(masha.portrait.modulate, Color.WHITE, "no dimming")
	await _close(scene)


func test_exit_from_the_view_is_static_on_setup() -> void:
	var scene := await _open(_table_of(4))
	var masha := _seat_of(scene, 3)
	var info: Dictionary = (scene.demo_view.data["seats"][3] as Dictionary).duplicate(true)
	info["out"] = true
	info["cards"] = 0
	masha.setup(info, "Маша", false, false, -1.0)
	expect_eq(masha.portrait.modulate, masha.gone_tint, "straight to the muted look")
	await tree.create_timer(masha.exit_glint_sec + 0.05).timeout
	expect_eq(masha.portrait.modulate, masha.gone_tint, "no glint on a plain render")
	expect_eq(masha.status_label.text, masha.exit_text(), "the mark")
	await _close(scene)


func test_own_exit_lights_the_count_before_the_dialog() -> void:
	var scene := await _open(_table_of(4))
	var me: int = scene.get("_view").me()
	var label: Label = scene.hand_head_label
	var next: Dictionary = scene.demo_view.data.duplicate(true)
	scene.match_events.ev_view.emit(next, [{"t": "out", "seat": me, "count": 1}])
	await tree.create_timer(scene.own_exit_accent_sec * 0.4 + 0.03).timeout
	expect(label.self_modulate.r > 1.0 and _warm(label.self_modulate), "the own count brightens softly and warmly")
	expect_eq(label.text, label.text.strip_edges(), "the text is untouched")
	await _wait_idle(scene)
	expect_eq(label.self_modulate, Color.WHITE, "the accent is gone before the table settles")
	await _close(scene)


func test_watch_dialog_text_has_no_zero_minus() -> void:
	var table: Script = load("res://src/game/scenes/table/table.gd")
	var none: String = table.out_dialog_text(0)
	expect(not none.contains("−0") and not none.contains("Минус"), "no «−0» and no empty penalty line")
	expect(none.contains("Дождитесь конца раздачи"), "still says what to do")
	var some: String = table.out_dialog_text(2)
	expect(some.contains("−2"), "the penalty is named")
	expect(some.length() < 70, "laconic")
	expect(not none.contains("Колода"), "short wording")


func test_a_run_of_exits_costs_no_time() -> void:
	var scene := await _open(_table_of(6))
	var next: Dictionary = scene.demo_view.data.duplicate(true)
	var events: Array = []
	for seat in [1, 2, 3, 4]:
		next = _exit_view(next, seat)
		events.append({"t": "out", "seat": seat, "count": 1})
	scene.match_events.ev_view.emit(next, events)
	await tree.create_timer(0.1).timeout
	expect(not scene.get("_busy"), "the exits never hold the queue")
	for seat in [1, 2, 3, 4]:
		expect(_seat_of(scene, seat).exit_shown(), "seat %d shows its exit" % seat)
	await _close(scene)


func test_exit_marks_fit_on_4_and_6_seats() -> void:
	for players in [4, 6]:
		for screen in [Vector2i(390, 844), Vector2i(720, 1280), Vector2i(1280, 720)]:
			var view := _table_of(players)
			var scene := await _open(view, screen)
			for seat in range(1, players):
				scene.match_events.ev_view.emit(_exit_view(scene.demo_view.data, seat), [])
			var all: Dictionary = scene.demo_view.data.duplicate(true)
			for seat in range(1, players):
				all["seats"][seat]["out"] = true
				all["seats"][seat]["cards"] = 0
			scene.match_events.ev_view.emit(all, [])
			await _wait_idle(scene)
			for i in 3:
				await tree.process_frame
			var plates: Array[Rect2] = []
			for seat in range(1, players):
				var node := _seat_of(scene, seat)
				var what := "%d seats %s seat %d" % [players, str(screen), seat]
				expect(node.exit_shown() and node.status_label.visible, what + ": mark shown")
				var font := node.status_label.get_theme_font(&"font")
				var wide := font.get_string_size(node.status_label.text, HORIZONTAL_ALIGNMENT_LEFT, -1, node.status_label.get_theme_font_size(&"font_size")).x
				expect(wide <= node.status_label.size.x + 1.0, what + ": the mark is not cut (%.0f of %.0f px)" % [wide, node.status_label.size.x])
				var plate := node.plate.get_global_rect()
				expect(node.get_global_rect().grow(2.0).encloses(plate), what + ": the plate stays in its seat")
				plates.append(plate)
			for a in plates.size():
				for b in range(a + 1, plates.size()):
					expect(not plates[a].intersects(plates[b]), "%d seats %s: plates %d and %d do not overlap" % [players, str(screen), a, b])
			await _close(scene)
