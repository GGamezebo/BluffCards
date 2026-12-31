extends TestCase

## The reactions sheet at the table: frequent rows (amber emotions, garnet | jade throws, teal phrases)
## and the catalog in one scroll, an emotion goes out at once, a throw is aimed at a portrait (tap on a
## ring throws, Esc gives up), sent reactions climb to the front of their row, a press beside closes.

const SAVE := "user://test_reaction_window.cfg"


func _open() -> Node:
	var viewport := SubViewport.new()
	viewport.size = Vector2i(720, 1280)
	tree.root.add_child(viewport)
	var scene: Node = load("res://src/game/scenes/table/table.tscn").instantiate()
	var usage := (load("res://src/game/scenes/table/reaction_usage.tres") as ReactionUsage).duplicate() as ReactionUsage
	DirAccess.remove_absolute(ProjectSettings.globalize_path(SAVE))
	usage.save_path = SAVE
	scene.reaction_usage = usage
	viewport.add_child(scene)
	scene.initialize(scene._default_data())
	for i in 5:
		await tree.process_frame
	return scene


func _close(scene: Node) -> void:
	scene.deinit()
	scene.get_parent().queue_free()
	DirAccess.remove_absolute(ProjectSettings.globalize_path(SAVE))
	await tree.process_frame


func _intents(scene: Node) -> Array:
	var sent: Array = []
	scene.match_events.ev_intent.connect(func(op: int, payload: Dictionary) -> void:
		if op == MatchOps.REACT:
			sent.append(payload))
	return sent


func _row(row: Control) -> Array[Button]:
	var out: Array[Button] = []
	for child in row.get_children():
		if child is Button:
			out.append(child)
	return out


func _metas(buttons: Array) -> Array:
	return buttons.map(func(b: Button) -> String: return str(b.get_meta("reaction", "")))


func test_quick_emoji_sends_at_once() -> void:
	var scene: Node = await _open()
	var sent := _intents(scene)
	scene._open_reactions()
	await tree.process_frame
	var sheet: ReactionsSheet = scene.reactions_sheet
	expect(sheet.visible, "the window opens")
	expect_eq(sheet.scroll.scroll_vertical, 0, "opens at the top")
	expect(sheet.catalog != null and not sheet.catalog_buttons().is_empty(), "the catalog is there")
	expect_eq(_row(sheet.emoji_row).size(), 6, "six frequent emotions")
	expect_eq(_row(sheet.tease_row).size(), 2, "two teasing throws")
	expect(_row(sheet.treat_row).size() == 3, "three pleasing throws")
	expect_eq(_row(sheet.phrase_row).size(), 4, "four frequent phrases")
	expect_eq((sheet.phrase_row as GridContainer).columns, 2, "phrases in two columns")
	expect_eq(sheet.tease_row.get_parent(), sheet.treat_row.get_parent(), "all throws on one line")
	expect(sheet.quick_buttons().all(func(b: Button) -> bool: return b.get_child_count(true) == 0 or b.find_children("*", "Label", true, false).is_empty()), "no counts on the buttons")
	for b: Button in _row(sheet.emoji_row):
		expect_eq(b.theme_type_variation, &"NoirReactionChipAmber", "amber emotions")
	for b: Button in _row(sheet.tease_row):
		expect_eq(b.theme_type_variation, &"NoirReactionChipGarnet", "garnet teasing throws")
	for b: Button in _row(sheet.treat_row):
		expect_eq(b.theme_type_variation, &"NoirReactionChipJade", "jade pleasing throws")
	for b: Button in _row(sheet.phrase_row):
		expect_eq(b.theme_type_variation, &"NoirPhraseButtonTeal", "teal phrases")
	for b: Button in _row(sheet.tease_row):
		expect(ReactionUsage.id_of(str(b.get_meta("reaction"))) in [0, 2, 5], "a teasing throw on the garnet side")
	expect_eq(_metas(_row(sheet.emoji_row))[0], "emoji:0", "the first frequent emotion")
	_row(sheet.emoji_row)[0].pressed.emit()
	expect(not sheet.visible, "the window closes")
	expect_eq(sent.size(), 1, "one reaction sent")
	if sent.size() == 1:
		expect_eq(sent[0], {"kind": "emoji", "id": 0, "target": -1}, "the first quick emotion")
	await _close(scene)


## A finger drag that starts on a button scrolls the sheet and sends nothing; a plain tap sends at once.
func test_finger_scrolls_over_buttons_and_a_tap_sends() -> void:
	var scene: Node = await _open()
	var sent := _intents(scene)
	scene._open_reactions()
	await tree.create_timer(0.4).timeout
	var sheet: ReactionsSheet = scene.reactions_sheet
	expect_eq(swipe_blockers(sheet.scroll), [] as Array[String], "nothing in the scroll swallows a swipe")
	var panel_before := sheet.panel.get_global_rect()
	var button := _row(sheet.emoji_row)[1]
	await finger(button, -240.0)
	expect(sheet.scroll.scroll_vertical > 0, "a finger over a button scrolls the sheet (%d)" % sheet.scroll.scroll_vertical)
	expect(sent.is_empty() and sheet.visible, "a swipe sends nothing and keeps the sheet")
	expect_eq(sheet.panel.get_global_rect(), panel_before, "the sheet stays where it is while scrolled")
	sheet.scroll.scroll_vertical = 0
	await tree.create_timer(0.3).timeout
	await finger(_row(sheet.emoji_row)[1], 0.0)
	expect_eq(sent.size(), 1, "a tap sends at once")
	expect(not sheet.visible, "and closes the sheet")
	await _close(scene)


## The panel has the same size every time it opens, whatever the rows were before.
func test_sheet_has_a_stable_size() -> void:
	var scene: Node = await _open()
	var sheet: ReactionsSheet = scene.reactions_sheet
	var sizes: Array[Vector2] = []
	for i in 2:
		scene._open_reactions()
		await tree.create_timer(0.3).timeout
		sizes.append(sheet.panel.size)
		sheet.hide()
	expect(sizes[0].is_equal_approx(sizes[1]), "the first and the next opening are alike")
	expect(absf(sheet.panel.position.x * 2.0 + sheet.panel.size.x - sheet.size.x) < 1.0, "centred with equal margins")
	await _close(scene)


func test_catalog_lists_every_open_reaction() -> void:
	var scene: Node = await _open()
	scene._open_reactions()
	await tree.process_frame
	var sheet: ReactionsSheet = scene.reactions_sheet
	var metas := _metas(sheet.catalog_buttons())
	expect_eq(metas.filter(func(m: String) -> bool: return m.begins_with("phrase:")).size(), 8, "eight phrases in the catalog")
	expect_eq(metas.filter(func(m: String) -> bool: return m.begins_with("emoji:")).size(), 8, "every free emotion in the catalog")
	await tree.create_timer(0.3).timeout
	var inside := InputEventMouseButton.new()
	inside.button_index = MOUSE_BUTTON_LEFT
	inside.pressed = true
	inside.position = sheet.panel.get_global_rect().get_center()
	sheet.get_viewport().push_input(inside)
	expect(sheet.visible, "a press on the sheet keeps it")
	var outside := InputEventMouseButton.new()
	outside.button_index = MOUSE_BUTTON_LEFT
	outside.pressed = true
	outside.position = Vector2(sheet.size.x * 0.5, sheet.panel.get_global_rect().position.y * 0.5)
	sheet.get_viewport().push_input(outside)
	expect(not sheet.visible, "a press beside the sheet closes it")
	await _close(scene)


func test_throw_is_aimed_at_a_portrait() -> void:
	var scene: Node = await _open()
	var sent := _intents(scene)
	var aim: ReactionAim = scene.reaction_aim
	scene.reactions_sheet.ev_aim.emit(1)
	await tree.process_frame
	expect(aim.aiming(), "aiming starts")
	var rings := aim.rings_layer.get_children()
	expect_eq(rings.size(), scene._seat_nodes.size(), "a ring per opponent")
	expect(sent.is_empty(), "nothing goes out before the aim")
	var seat: int = scene._seat_nodes.keys()[0]
	aim.ev_aimed.emit(seat)
	aim._stop()
	expect_eq(sent.size(), 1, "the throw goes out")
	if sent.size() == 1:
		expect_eq(sent[0], {"kind": "throw", "id": 1, "target": seat}, "rose at the chosen seat")
	scene.reactions_sheet.ev_aim.emit(0)
	await tree.process_frame
	aim.cancel()
	expect(not aim.aiming(), "Esc / a tap beside gives up")
	expect_eq(sent.size(), 1, "a cancelled aim sends nothing")
	await _close(scene)


func test_used_reactions_climb_into_quick() -> void:
	var scene: Node = await _open()
	var sheet: ReactionsSheet = scene.reactions_sheet
	for i in 3:
		scene._sent.clear()
		scene._send_reaction("emoji", 2, -1)
	scene._open_reactions()
	await tree.process_frame
	var first := _row(sheet.emoji_row)[0]
	expect_eq(str(first.get_meta("reaction", "")), "emoji:2", "the used emotion leads «Частые»")
	var side_first := scene.quick_side.icons_box.get_child(0) as Button
	expect(side_first.icon == scene.reaction_set.icon("emoji", 2), "the side panel follows")
	await _close(scene)


func test_overlapping_hits_leave_the_portrait_in_place() -> void:
	var scene: Node = await _open()
	var node: TableSeat = scene._seat_nodes.values()[0]
	var rest := node.portrait.position
	scene._on_throw_hit(0, int(scene._seat_nodes.keys()[0]))
	await tree.create_timer(0.1).timeout
	scene._on_throw_hit(2, int(scene._seat_nodes.keys()[0]))
	await tree.create_timer(0.6).timeout
	expect(node.portrait.position.is_equal_approx(rest), "the portrait is back on its spot (%s vs %s)" % [node.portrait.position, rest])
	await _close(scene)


func test_unknown_throw_still_lets_the_next_one_land() -> void:
	var scene: Node = await _open()
	var hits: Array = []
	scene.reaction_fx.ev_throw_hit.connect(func(id: int, target: int) -> void: hits.append([id, target]))
	var seats: Array = scene._seat_nodes.keys()
	scene._on_reaction({"seat": seats[0], "kind": "throw", "id": 99, "target": seats[1]})
	scene._on_reaction({"seat": seats[0], "kind": "throw", "id": 0, "target": seats[2]})
	await tree.create_timer(scene.reaction_fx.feel().throw_sec + 0.2).timeout
	expect_eq(hits, [[0, seats[2]]], "only the known throw lands, on its own target")
	await _close(scene)


## The rewards of levels stand in the window, are sent by their numbers and disappear with their account.
func test_earned_reactions_at_the_table() -> void:
	var scene: Node = await _open()
	var sent := _intents(scene)
	var profile := PlayerProfile.new()
	profile.apply({"user_id": "me", "level_items": [{"level": 10, "kind": "throw", "id": "cake"}, {"level": 7, "kind": "emoji", "id": "wink"}]})
	scene.profile = profile
	profile.changed.connect(scene._fill_quick_side)
	scene._fill_quick_side()
	scene._open_reactions()
	await tree.process_frame
	var sheet: ReactionsSheet = scene.reactions_sheet
	var metas := _metas(sheet.catalog_buttons())
	expect(not metas.has("phrase:8"), "the phrase is not earned")
	expect(metas.has("emoji:8"), "the wink is there")
	var cake: Button = null
	for b: Button in _row(sheet.tease_row) + sheet.catalog_buttons():
		if str(b.get_meta("reaction", "")) == "throw:5":
			expect_eq(b.theme_type_variation, &"NoirReactionChipGarnet", "cake is a negative throw")
			cake = b
			break
	expect(cake != null, "the cake too")
	if cake != null:
		cake.pressed.emit()
	await tree.process_frame
	expect(scene.reaction_aim.aiming() and sent.is_empty(), "a cake is aimed like any throw")
	scene.reaction_aim.cancel()
	expect(sent.is_empty(), "and may be given up")
	scene._send_reaction("phrase", 8, -1)
	expect(sent.is_empty(), "a locked one is never sent")
	scene._send_reaction("emoji", 8, -1)
	expect_eq(sent, [{"kind": "emoji", "id": 8, "target": -1}], "an earned one is")
	scene._open_reactions()
	expect(sheet.visible, "the first account is browsing reactions")
	profile.apply({"user_id": "other"})
	expect(not sheet.visible, "the next account cannot see the old sheet")
	scene._start_aim(0)
	expect(scene.reaction_aim.aiming(), "a free throw is ready")
	profile.apply({"user_id": "third"})
	expect(not scene.reaction_aim.aiming(), "the previous aim is cancelled")
	scene._sent.clear()
	scene._send_reaction("emoji", 8, -1)
	expect_eq(sent.size(), 1, "the next account cannot use it")
	await _close(scene)


## Who does not own them sees them whole.
func test_earned_reactions_are_seen_by_everybody() -> void:
	var scene: Node = await _open()
	var fx: ReactionFx = scene.reaction_fx
	var seat: int = scene._seat_nodes.keys()[0]
	scene._on_reaction({"seat": seat, "kind": "emoji", "id": 8, "target": -1})
	expect(fx.get_children().any(func(c: Node) -> bool: return c is EmojiPop and c.medal.get_children().any(func(m: Node) -> bool: return m is WinkMedal)), "the medal winks")
	scene._on_reaction({"seat": seat, "kind": "phrase", "id": 8, "target": -1})
	expect_eq(scene._seat_nodes[seat].bubble.label.text, "Твой ход!", "the phrase")
	var hits: Array = []
	fx.ev_throw_hit.connect(func(id: int, target: int) -> void: hits.append([id, target]))
	scene._on_reaction({"seat": seat, "kind": "throw", "id": 5, "target": scene.table_view.own_seat()})
	await tree.create_timer(1.0).timeout
	expect_eq(hits, [[5, scene.table_view.own_seat()]], "the cake lands on me")
	scene._on_reaction({"seat": seat, "kind": "emoji", "id": 77, "target": -1})
	scene._on_reaction({"seat": seat, "kind": "throw", "id": 77, "target": 0})
	expect(true, "a number of a later version breaks nothing")
	await _close(scene)
