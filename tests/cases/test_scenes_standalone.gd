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
	expect_eq(trick.claim_label.text, "Три короля", "claim includes packet size")
	expect(not (node.get("check_button") as Button).visible, "check uses packet cards")
	expect((node.get("transfer_button") as Button).visible, "«Перевести» shown on my reply")
	expect_eq((node.get("seats_layer") as Control).get_child_count(), 3, "three opponents at the felt")
	# «Не верю» → the packet spreads into three pickable backs.
	(node.get("check_button") as Button).pressed.emit()
	await tree.process_frame
	expect_eq(trick.backs.get_child_count(), 3, "packet spread for the check")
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
	expect(bool(search.get("seats_box").get("shuffling")), "search shows animated deck")
	await _close(search)
	var room := await _run_scene("res://src/game/scenes/room/room.tscn")
	expect_eq((room.get("seats_box") as Container).get_child_count(), 4, "four room seats")
	expect((room.get("start_button") as Button).visible, "host sees «Начать»")
	await _close(room)
	var result := await _run_scene("res://src/game/scenes/result/result.tscn")
	expect_eq((result.get("winner_names") as Label).text, "Маша", "winner name")
	await _close(result)


func test_transfer_selection_and_return_from_away() -> void:
	var node := await _run_scene("res://src/game/scenes/table/table.tscn")
	var hand := node.get("hand") as HandView
	var transfer := node.get("transfer_button") as Button
	var events := node.get("match_events") as MatchEvents
	var view: Dictionary = (node.get("demo_view") as TableView).data.duplicate(true)
	var away := node.get("away_dialog") as ModalDialog
	var own := node.get("own_avatar") as Avatar
	expect(own.ring, "own avatar marks my turn")
	expect(transfer.disabled, "empty selection disables transfer")
	(hand.fan.get_child(0) as CardFace).button_pressed = true
	expect(not transfer.disabled, "selecting a card enables transfer immediately")
	# A flight temporarily disables input but must preserve the selected cards.
	events.ev_view.emit(view.duplicate(true), [{"t": "turn", "seat": 3, "to": 0}])
	expect(not transfer.visible, "transfer hidden during motion")
	expect((hand.fan.get_child(0) as CardFace).disabled, "hand input locked during motion")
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
	hand.call("_process", 0.5)
	expect_eq(hand.selected().size(), 1, "holding selects only the starting card")
	hand.call("_paint_card", hand.fan.get_child(1))
	hand.call("_paint_card", hand.fan.get_child(1))
	expect_eq(hand.selected().size(), 2, "painting adds visited cards once")
	hand.call("_begin_hold", hand.fan.get_child(0))
	hand.call("_process", 0.5)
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
	expect_eq(first.get_node("ClaimFace/Rank").text, "К", "check cards display the public claim")
	expect(not first.get_node("Art").visible, "eyes are replaced on selectable backs")
	expect_eq(first.get_node("ClaimFace/Question").text, "?", "unknown suit is marked with a question")
	view["deal"]["claim"] = 9
	node.match_events.ev_view.emit(view.duplicate(true), [])
	first = node.trick.backs.get_child(0) as CardBack
	expect_eq(first.get_node("ClaimFace/Rank").text, "В", "same-size packet refreshes when the claim changes")
	view["deal"]["actor"] = 1
	node.match_events.ev_view.emit(view, [])
	first = node.trick.backs.get_child(0) as CardBack
	expect(not first.get_node("Art").visible, "played packet keeps its claim during another turn")
	expect(first.get_node("ClaimFace").visible, "claim stays visible independently of picking permission")
	await _close(node)
