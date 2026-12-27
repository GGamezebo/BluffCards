extends TestCase

## Every screen runs alone (F6) on its demo view (rule: scenes start without HFSM / parent).


func _run_scene(path: String) -> Node:
	var node := (load(path) as PackedScene).instantiate()
	tree.root.add_child(node)
	tree.current_scene = node
	# IScene._ready initializes isolated runs; it ran before current_scene was set, so do it here.
	(node as IScene).initialize((node as IScene)._default_data())
	await tree.process_frame
	await tree.process_frame
	return node


func _close(node: Node) -> void:
	(node as IScene).deinit()
	node.queue_free()
	await tree.process_frame


func test_table_demo() -> void:
	var node := await _run_scene("res://src/game/scenes/table/table.tscn")
	var hand := node.get("hand") as HandView
	expect_eq(hand.fan.get_child_count(), 7, "seven cards in the fan")
	var trick := node.get("trick") as TrickView
	var masha: TableSeat = (node.get("_seat_nodes") as Dictionary)[3]
	expect(masha.bubble.visible and masha.bubble.label.text == "Короли!", "the claimant shouts the rank over the portrait")
	expect(not masha.turn_glow.visible, "the claimant has no timer and no red mark")
	expect(masha.find_children("*", "Panel", true, false).all(func(node: Node) -> bool: return (node as Control).theme_type_variation != &"NoirArchTarget" and (node as Control).theme_type_variation != &"NoirRoundTarget"), "no red target rim on a seat")
	masha.setup({"seat": 3, "cards": 2}, "Маша", true, false, 0.25)
	expect(masha.turn_glow.visible, "the acting player's arch is the timer glow")
	var own_clock := node.get("turn_glow") as TurnGlow
	expect(own_clock.core.width >= 4.0, "the local clock remains legible on a short phone")
	expect(masha.turn_glow.core.width > own_clock.core.width, "the smaller portrait gets a stronger timer")
	expect(absf(masha.turn_glow.ratio - 0.25) < 0.01, "the arch shows the time left")
	expect(masha.find_children("*", "ProgressBar").is_empty(), "no horizontal timer bar on the seats")
	expect(not (node.get("check_button") as Button).visible, "check uses packet cards")
	expect(not (node.get("transfer_button") as Button).visible, "no action before cards are chosen")
	expect((node.get("turn_plate") as Control).visible, "the turn plate holds the bottom bar")
	expect_eq((node.get("seats_layer") as Control).get_child_count(), 3, "three opponents at the table")
	# One deck back, picked when the table opens, on every face-down card.
	var back: Texture2D = (node.get("deck_stack") as CardStack).back_texture
	expect((node.get("deck_backs") as DeckBacks).backs.has(back), "the deck is one of the deck backs")
	expect_eq(masha.hand_stack.back_texture, back, "the opponents' stacks show the same back")
	expect_eq(trick.pile_view.stack.back_texture, back, "the pile shows the same back")
	# Flights pass over the portraits, never under them.
	var seats_z := (node.get("seats_layer") as CanvasItem).z_index
	expect((node.get("motion") as CanvasItem).z_index > seats_z, "flying cards stay over the seats")
	expect((node.get("four_burst") as CanvasItem).z_index > seats_z, "the open four covers the seats")
	(hand.fan.get_child(0) as CardFace).button_pressed = true
	expect((node.get("transfer_button") as Button).visible, "«Перевести» takes the turn plate's place once a card is chosen")
	expect(not (node.get("turn_plate") as Control).visible, "the gold action replaces the turn plate")
	hand.clear_button.pressed.emit()
	# «Не верю» → the packet spreads into three pickable backs.
	(node.get("check_button") as Button).pressed.emit()
	await tree.process_frame
	expect_eq(trick.backs.get_child_count(), 3, "packet spread for the check")
	expect_eq((trick.backs.get_child(0) as CardBack).back_texture, back, "the packet's closed cards show the same back")
	# Series: my seat is out of the series → «Вы выбыли» with a way home.
	var view: Dictionary = (node.get("demo_view") as TableView).data.duplicate(true)
	view["mode"] = "series"
	view["seats"][0]["alive"] = false
	view["deal"]["actor"] = 1
	var events := load("res://src/game/scenes/match_session/match_events.tres") as MatchEvents
	events.ev_view.emit(view, [])
	await tree.process_frame
	var watch := node.get("watch_dialog") as ModalDialog
	expect(watch.visible, "eliminated dialog shown")
	expect_eq(watch.title_label.text, "Вы выбыли", "eliminated title")
	expect(watch.secondary_button.visible, "«На главную» offered")
	await _close(node)


func test_lobby_search_room_result() -> void:
	var lobby := await _run_scene("res://src/game/scenes/lobby/lobby.tscn")
	expect((lobby.get("home_window") as Control).visible, "home window open")
	await _close(lobby)
	var search := await _run_scene("res://src/game/scenes/search/search.tscn")
	expect(search.get("fan") is SuspectFan, "search shows the portrait fan")
	await _close(search)
	var room := await _run_scene("res://src/game/scenes/room/room.tscn")
	expect_eq((room.get("seats_box") as Container).get_child_count(), 4, "four room seats")
	expect((room.get("start_button") as Button).visible, "host sees «Начать»")
	await _close(room)
	var result := await _run_scene("res://src/game/scenes/result/result.tscn")
	expect_eq((result.get("winner_names") as Label).text, "2 место", "personal result")
	await _close(result)


func test_transfer_selection_and_return_from_away() -> void:
	var node := await _run_scene("res://src/game/scenes/table/table.tscn")
	var hand := node.get("hand") as HandView
	var transfer := node.get("transfer_button") as Button
	var events := node.get("match_events") as MatchEvents
	var view: Dictionary = (node.get("demo_view") as TableView).data.duplicate(true)
	var away := node.get("away_dialog") as ModalDialog
	var plate := node.get("turn_plate") as Control
	expect_eq(plate.theme_type_variation, &"NoirBoardMine", "the turn plate marks my turn")
	expect(transfer.disabled, "empty selection disables transfer")
	var glow := node.get("turn_glow") as TurnGlow
	expect(glow.visible, "the turn plate shows the time as a glowing outline")
	expect(plate.find_children("*", "ProgressBar").is_empty(), "no horizontal timer bar on the plate")
	(hand.fan.get_child(0) as CardFace).button_pressed = true
	expect(not transfer.disabled, "selecting a card enables transfer immediately")
	expect(glow.visible, "the action button keeps the same glowing outline")
	node.set("_turn_left", float(node.get("_turn_total")) * 0.5)
	node.call("_update_timer")
	expect(absf(glow.ratio - 0.5) < 0.01, "button outline follows the turn time")
	var shown := glow.shown_points()
	expect(shown.size() > 1 and shown[0].y > glow.size.y * 0.5, "half the time gone: the outline starts below the middle")
	expect(absf(shown[shown.size() - 1].x - glow.size.x * 0.5) < 1.0, "the outline ends at the top middle")
	# A flight temporarily disables input but must preserve the selected cards.
	events.ev_view.emit(view.duplicate(true), [{"t": "turn", "seat": 3, "to": 0}])
	expect(not transfer.visible, "transfer hidden during motion")
	expect(not (hand.fan.get_child(0) as CardFace).disabled, "turn marker motion keeps hand preselection available")
	await tree.create_timer(0.8).timeout
	expect(not transfer.disabled, "selection usable again after motion")
	# Timeout notification, return click, then older queued renders before the ACK.
	view["seats"][0]["away"] = true
	events.ev_view.emit(view.duplicate(true), [])
	expect(away.visible, "two skips show return dialog")
	var sent: Array = []
	var capture := func(op: int, _payload: Dictionary) -> void: sent.append(op)
	events.ev_intent.connect(capture)
	away.primary_button.pressed.emit()
	expect_eq(sent, [MatchOps.BACK], "return sends BACK exactly once")
	node.call("_render")
	expect(not away.visible, "stale rendered state does not reopen return dialog")
	# ACK is received while a flight is still pending.
	node.set("_busy", true)
	view["seats"][0]["away"] = false
	view["deal"]["turn_left"] = 20.0
	events.ev_view.emit(view.duplicate(true), [])
	expect(not away.visible, "ACK closes notification without waiting for animations")
	node.set("_busy", false)
	node.call("_pump")
	await tree.process_frame
	(hand.fan.get_child(0) as CardFace).button_pressed = true
	expect(not transfer.disabled, "transfer works after returning")
	expect(float(node.get("_turn_left")) > 19.0, "BACK refreshes timer for the same turn")
	# A later independent absence must still be reported.
	view["seats"][0]["away"] = true
	events.ev_view.emit(view.duplicate(true), [])
	expect(away.visible, "new absence still opens dialog")
	events.ev_intent.disconnect(capture)
	await _close(node)


func test_transfer_grouped_hand_and_mandatory_check() -> void:
	var node := await _run_scene("res://src/game/scenes/table/table.tscn")
	var hand := node.get("hand") as HandView
	var transfer := node.get("transfer_button") as Button
	var events := node.get("match_events") as MatchEvents
	var view: Dictionary = node.demo_view.data.duplicate(true)
	view["hand"] = [8, 9, 10, 16, 17, 18, 24, 25, 26]
	view["seats"][0]["cards"] = 9
	events.ev_view.emit(view.duplicate(true), [])
	await tree.process_frame
	expect_eq(hand.fan.get_child_count(), 9, "every large-hand card is available")
	(hand.fan.get_child(0) as CardFace).button_pressed = true
	expect(not transfer.disabled, "group selection enables transfer")
	hand.clear_button.pressed.emit()
	expect(transfer.disabled, "clear selection disables transfer")
	hand.call("_begin_hold", hand.fan.get_child(0))
	expect_eq(hand.selected().size(), 1, "holding selects only the starting card")
	hand.call("_paint_card", hand.fan.get_child(1))
	hand.call("_paint_card", hand.fan.get_child(1))
	expect_eq(hand.selected().size(), 2, "painting adds visited cards once")
	hand.call("_begin_hold", hand.fan.get_child(0))
	expect_eq(hand.selected().size(), 1, "holding selected card erases only that card")
	hand.call("_paint_card", hand.fan.get_child(1))
	expect(hand.selected().is_empty(), "erase gesture clears visited cards")
	hand.call("_paint_card", hand.fan.get_child(2))
	expect(hand.selected().is_empty(), "erase gesture never selects unselected cards")
	view["deal"]["mandatory"] = true
	events.ev_view.emit(view.duplicate(true), [])
	expect(not transfer.visible, "last packet requires check instead of transfer")
	expect(not (trick_card(node) as BaseButton).disabled, "mandatory packet remains pickable")
	await _close(node)


func trick_card(node: Node) -> Node:
	return (node.get("trick") as TrickView).backs.get_child(0)


func test_check_cards_follow_public_claim() -> void:
	var node := await _run_scene("res://src/game/scenes/table/table.tscn")
	var view: Dictionary = node.demo_view.data.duplicate(true)
	var first := node.trick.backs.get_child(0) as CardBack
	expect_eq(first.get_node("Body/ClaimFace/Rank").text, "К", "check cards display the public claim")
	expect(not first.get_node("Body/Art").visible, "the back is replaced by the claim card")
	var mark := first.get_node("Body/ClaimFace/Mark") as TextureRect
	expect(mark.is_visible_in_tree() and mark.texture == preload("res://assets/art/noir/claim_question.svg"), "the hidden card is marked with a question")
	view["deal"]["claim"] = 9
	node.match_events.ev_view.emit(view.duplicate(true), [])
	first = node.trick.backs.get_child(0) as CardBack
	expect_eq(first.get_node("Body/ClaimFace/Rank").text, "В", "same-size packet refreshes when the claim changes")
	view["deal"]["actor"] = 1
	node.match_events.ev_view.emit(view, [])
	first = node.trick.backs.get_child(0) as CardBack
	expect(not first.get_node("Body/Art").visible, "played packet keeps its claim during another turn")
	expect(first.get_node("Body/ClaimFace").visible, "claim stays visible independently of picking permission")
	await _close(node)
