extends TestCase

## The reactions window at the table: «Частые» open in one tap, an emotion goes out at once, a throw
## is aimed at a portrait (tap on a ring throws, Esc gives up), sent reactions climb into «Частые».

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


func _chips(sheet: ReactionsSheet) -> Array[Node]:
	return sheet.quick.icons_box.get_children()


func test_quick_emoji_sends_at_once() -> void:
	var scene: Node = await _open()
	var sent := _intents(scene)
	scene._open_reactions()
	await tree.process_frame
	var sheet: ReactionsSheet = scene.reactions_sheet
	expect(sheet.visible, "the window opens")
	expect_eq(_chips(sheet).size(), 6, "six quick icons")
	expect_eq(sheet.quick.phrases_grid.get_child_count(), 4, "four quick phrases")
	expect(not sheet.full_box.visible, "categories are folded")
	(_chips(sheet)[0] as Button).pressed.emit()
	expect(not sheet.visible, "the window closes")
	expect_eq(sent.size(), 1, "one reaction sent")
	if sent.size() == 1:
		expect_eq(sent[0], {"kind": "emoji", "id": 0, "target": -1}, "the first quick emotion")
	await _close(scene)


func test_more_opens_categories() -> void:
	var scene: Node = await _open()
	scene._open_reactions()
	await tree.process_frame
	var sheet: ReactionsSheet = scene.reactions_sheet
	sheet.more_button.pressed.emit()
	await tree.process_frame
	expect(sheet.full_box.visible, "«Ещё» shows the categories")
	expect_eq(sheet.grid.get_child_count(), 8, "eight phrases in the first tab")
	sheet.tabs.ev_selected.emit(2)
	expect_eq(sheet.grid.get_child_count(), MatchOps.THROW_COUNT, "the throws tab")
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
	var first := _chips(sheet)[0] as Button
	expect(first.icon == scene.reaction_set.icon("emoji", 2), "the used emotion leads «Частые»")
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
	sheet.more_button.pressed.emit()
	expect_eq(sheet.grid.get_child_count(), 8, "the phrase is not earned")
	sheet.tabs.ev_selected.emit(1)
	expect_eq(sheet.grid.get_child_count(), 9, "the wink is there")
	sheet.tabs.ev_selected.emit(2)
	expect_eq(sheet.grid.get_child_count(), 6, "the cake too")
	(sheet.grid.get_child(5) as Button).pressed.emit()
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
