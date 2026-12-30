extends TestCase

func _open(path: String, viewport_size := Vector2i(720, 1280)) -> Node:
	var viewport := SubViewport.new()
	viewport.size = viewport_size
	tree.root.add_child(viewport)
	var scene: Node = load(path).instantiate()
	viewport.add_child(scene)
	scene.initialize(scene._default_data())
	await _layout()
	return scene

func _layout() -> void:
	for i in 4:
		await tree.process_frame

func _close(scene: Node) -> void:
	scene.deinit()
	scene.get_parent().queue_free()
	await tree.process_frame

func test_match_slots_phone_and_desktop() -> void:
	for viewport_size in [Vector2i(720, 1280), Vector2i(720, 1560), Vector2i(2048, 1280)]:
		var scene := await _open("res://src/game/scenes/table/table.tscn", viewport_size)
		var view: Dictionary = scene.demo_view.data.duplicate(true)
		view["hand"] = range(39)
		for count in [4, 6]:
			while view["seats"].size() < count:
				var seat: Dictionary = view["seats"][1].duplicate(true)
				seat["seat"] = view["seats"].size()
				seat["name"] = "Очень длинное имя игрока"
				view["seats"].append(seat)
			view["deal"]["phase"] = "reply"
			scene.match_events.ev_view.emit(view.duplicate(true), [])
			await _layout()
			var centre: Vector2 = scene.trick.center_global()
			var hand_rect: Rect2 = scene.hand.get_global_rect()
			expect(hand_rect.end.y <= viewport_size.y - 20, "hand stays inside safe bottom at %s/%d" % [viewport_size, count])
			expect(scene.transfer_button.get_global_rect().position.y >= hand_rect.end.y - 1.0, "the action in the bottom bar does not cover the hand")
			for seat in scene.seats_layer.get_children():
				expect(seat.get_global_rect().end.y <= scene.trick.global_position.y, "opponent does not cover match stage")
			var clip := scene.hand.fan.get_parent() as Control
			var mask := scene.hand.get_parent() as CanvasItem
			expect(not clip is ScrollContainer, "the hand never scrolls")
			expect(not scene.hand_frame.visible and mask.clip_children == CanvasItem.CLIP_CHILDREN_DISABLED, "the hand has no frame or mask")
			view["deal"]["phase"] = "open"
			scene.match_events.ev_view.emit(view.duplicate(true), [])
			await _layout()
			expect(scene.trick.center_global().distance_to(centre) < 1, "opening does not move match centre")
			for rank in scene.picker.get_children():
				if rank is Button:
					expect(scene.picker.get_global_rect().grow(0.5).encloses(rank.get_global_rect()), "all thirteen rank choices fit")
			expect(scene.declare_button.get_global_rect().position.y >= scene.hand.get_global_rect().end.y - 1.0, "declare sits in the bottom bar under the hand")
		await _close(scene)

func test_online_friend_shortcut() -> void:
	var scene := await _open("res://src/game/scenes/lobby/lobby.tscn")
	var window: FriendsWindow = scene.friends_window
	var data := {"friends": [{"id": "f", "state": 0, "name": "Александра Сокол"},
		{"id": "s", "state": 1, "name": "Исходящая", "online": true}]}
	scene.online_events.ev_social.emit(data)
	expect(not scene.online_badge.visible, "outgoing is not a friend")
	scene.online_events.ev_friend_presence.emit("f", true)
	expect(scene.online_badge.visible, "online friend marks the dock")
	scene.get_node("Column/Frame/Dock/Friends").pressed.emit()
	await _layout()
	var calls := []
	window.ev_create_room.connect(func(ids: Array) -> void: calls.append(ids))
	var invite := window.list.find_child("Invite", true, false) as Button
	expect(invite != null and invite.is_visible_in_tree(), "online friend can be invited")
	invite.pressed.emit()
	expect_eq(calls, [["f"]], "only one target")
	window._toggle_invite("f")
	expect(window.list.find_child("Invite", true, false) == null, "separate group selection")
	window.main_button.pressed.emit()
	expect_eq(calls, [["f"], ["f"]], "group action kept")
	scene.online_events.ev_friend_presence.emit("", false)
	expect(not scene.online_badge.visible and window._invited.has("f"), "disconnect hides the dot and keeps the selection")
	await _close(scene)


func test_requests_badge_and_order() -> void:
	var scene := await _open("res://src/game/scenes/lobby/lobby.tscn")
	var window: FriendsWindow = scene.friends_window
	var friends := [{"id":"sent", "name":"А", "state":1}, {"id":"off", "name":"Б", "state":0},
		{"id":"on", "name":"В", "state":0, "online":true}, {"id":"in", "name":"Г", "state":2}]
	scene.online_events.ev_social.emit({"friends": friends})
	expect(scene.online_badge.visible and scene.online_badge.text == "1" and scene.requests_badge.visible and scene.requests_badge.text == "1", "only incoming requests count")
	window.tabs.ev_selected.emit(2)
	scene.get_node("Column/Frame/Dock/Friends").pressed.emit()
	await _layout()
	expect_eq(window.tabs.selected, 0, "badge opens friends")
	var keys := []
	for child in window.list.get_children():
		if child is Tile:
			keys.append(child.key)
	expect_eq(keys, ["in", "on", "off", "sent"], "requests, online, offline, outgoing")
	expect(scene.requests_badge.visible, "viewing does not accept")
	expect(not scene.online_badge.get_global_rect().intersects(scene.requests_badge.get_global_rect()), "both counts fit")
	scene.online_events.ev_friend_presence.emit("off", true)
	expect_eq(scene.online_badge.text, "2", "online count changes independently of requests")
	scene.online_events.ev_friend_presence.emit("off", false)
	await _layout()
	window._toggle_invite("on")
	var answers := []
	var receive := func(id: String) -> void: answers.append(id)
	window.ev_add_friend.connect(receive)
	var tile: Tile = window.list.get_child(1)
	tile.pressed.emit()
	tile.pressed.emit()
	expect_eq(answers, ["in"], "one accept per request")
	scene.online_events.ev_friend_answer.emit("in", "")
	expect(scene.requests_badge.visible and not window.list.get_child(1).disabled, "failure lets the player retry")
	window.list.get_child(1).pressed.emit()
	scene.online_events.ev_friend_answer.emit("in", "friend")
	expect(not scene.requests_badge.visible and window._invited.has("on"), "accepted, existing invitations kept")
	scene.online_events.ev_social.emit({})
	expect(window._invited.is_empty(), "old account selection cleared")
	await _close(scene)


func test_navigation_and_foreground_escape() -> void:
	var scene := await _open("res://src/game/scenes/lobby/lobby.tscn")
	var dock := scene.get_node("Column/Frame/Dock")
	dock.get_child(1).pressed.emit()
	expect(scene.games_window.visible, "last games are reachable from persistent dock")
	dock.get_child(3).pressed.emit()
	expect(scene.friends_window.visible, "friends is reachable from persistent dock")
	dock.get_child(2).pressed.emit()
	expect(scene.leaders_window.visible, "leaders replaces previous destination")
	expect_eq(scene.window_stack.window_stack.size(), 2, "top-level navigation does not accumulate a back chain")
	scene.fee_dialog.open_dialog("Проверка", "", "Готово")
	var escape := InputEventAction.new()
	escape.action = &"ui_cancel"
	escape.pressed = true
	scene.window_stack._input(escape)
	expect(scene.leaders_window.visible, "escape does not navigate underneath a dialog")
	scene.fee_dialog._unhandled_input(escape)
	expect(not scene.fee_dialog.visible, "escape closes foreground dialog")
	scene.window_stack._input(escape)
	expect(scene.home_window.visible, "next escape returns to home")
	await _close(scene)

func test_primary_actions_stay_on_screen() -> void:
	for kind in ["room", "result"]:
		var scene := await _open("res://src/game/scenes/%s/%s.tscn" % [kind, kind])
		var button: Button = scene.start_button if kind == "room" else scene.again_button
		expect(button.get_global_rect().end.y < 1280, "primary action is above the safe bottom")
		var scroll := scene.get_node("Column/Frame/Paper/Scroll") as ScrollContainer
		var before := button.global_position
		scroll.scroll_vertical = 10000
		await _layout()
		expect_eq(button.global_position, before, "scrolling content does not move primary action")
		await _close(scene)

func test_connection_shutdown_after_table_detaches() -> void:
	var scene := await _open("res://src/game/scenes/table/table.tscn")
	var dialog := scene.offline_dialog as ModalDialog
	var events := scene.match_events as MatchEvents
	events.ev_connection.emit(false)
	expect(dialog.visible, "live disconnect still opens reconnect dialog")
	dialog.close()
	var viewport := scene.get_parent()
	viewport.remove_child(scene)
	# Reproduce socket shutdown before the registry calls table.deinit().
	events.ev_connection.emit(false)
	expect(not dialog.visible, "detached table no longer listens to socket changes")
	scene._on_connection(false)
	expect(not dialog.visible, "late direct connection callback is ignored")
	dialog.open_dialog("Late shutdown event", "", "OK")
	expect(not dialog.visible, "detached modal ignores opening without a viewport")
	scene.deinit()
	scene.free()
	viewport.queue_free()
	await tree.process_frame

func _center(card: Control) -> Vector2:
	return card.position + card.size * 0.5

func test_rank_stacks_one_to_thirteen() -> void:
	for viewport_size in [Vector2i(720, 1280), Vector2i(2048, 1280)]:
		var scene := await _open("res://src/game/scenes/table/table.tscn", viewport_size)
		var hand := scene.hand as HandView
		var previous_width := 10000.0
		for count in range(1, 14):
			var cards: Array = []
			for rank in count:
				for suit in 3:
					cards.append(rank * 4 + suit)
			hand.setup(cards, true, [])
			await _layout()
			var first := hand.fan.get_child(0) as CardFace
			expect(first.size.x <= previous_width or is_equal_approx(first.size.x, previous_width), "cards get larger as ranks disappear")
			previous_width = first.size.x
			for rank in count:
				var top := hand.fan.get_child(rank * 3) as CardFace
				var lower := hand.fan.get_child(rank * 3 + 1) as CardFace
				expect(is_equal_approx(top.rotation, lower.rotation), "a rank shares one tilt")
				var along := (_center(lower) - _center(top)).rotated(-top.rotation)
				expect(absf(along.x) < 0.5 and along.y > 0.0, "duplicates stack along their column")
				if rank + 1 < count:
					var next := hand.fan.get_child((rank + 1) * 3) as CardFace
					expect(next.rotation >= top.rotation, "the fan opens from left to right")
					expect(_center(next).x > _center(top).x and _center(next).x - _center(top).x < top.size.x, "higher rank overlaps lower rank")
			for child in hand.fan.get_children():
				var card := child as CardFace
				var point := card.corner_suit.get_global_transform() * (card.corner_suit.size * 0.5)
				expect(hand.fan.get_parent().get_global_rect().has_point(point), "every card has a visible suit corner")
				hand._visited.clear()
				hand._selected.clear()
				hand._erase = false
				hand._paint_at(point)
				expect_eq(hand.selected(), [card.card], "painting hits the exposed card rather than a covered neighbour")
		await _close(scene)


func test_company_gather_only_online_members() -> void:
	var scene := await _open("res://src/game/scenes/lobby/lobby.tscn")
	var window: FriendsWindow = scene.friends_window
	scene.online_events.ev_social.emit({"friends": [
		{"id": "online", "name": "А", "state": 0, "online": true},
		{"id": "other", "name": "Б", "state": 0, "online": true},
		{"id": "sent", "name": "В", "state": 1, "online": true},
		{"id": "away", "name": "Г", "state": 0}],
		"companies": [{"id": "team", "name": "Пятница", "code": "ABC123",
			"members": ["online", "online", "away", "sent", "gone"]}]})
	scene.get_node("Column/Frame/Dock/Friends").pressed.emit()
	window._toggle_invite("online")
	expect(window.new_company_button.visible, "save selected friends directly")
	window.tabs.ev_selected.emit(1)
	await _layout()
	var calls := []
	var opened := func(id: String) -> void: calls.append([id])
	var gather := func(id: String, ids: Array) -> void: calls.append([id, ids])
	scene.online_events.ev_open_company.connect(opened)
	scene.online_events.ev_gather_company.connect(gather)
	window.list.get_child(1).pressed.emit()
	expect_eq(calls, [["team"]], "plain open sends nothing")
	var button := window.list.find_child("Invite", true, false) as Button
	expect(button != null, "gather shortcut for online members")
	if button != null:
		button.pressed.emit()
	expect_eq(calls, [["team"], ["team", ["online"]]], "only unique online friends in this company")
	scene.online_events.ev_friend_presence.emit("online", false)
	expect(window.list.find_child("Invite", true, false) == null, "hide when nobody is available")
	scene.online_events.ev_open_company.disconnect(opened)
	scene.online_events.ev_gather_company.disconnect(gather)
	await _close(scene)


func test_shared_company_presence_is_separate_from_friends() -> void:
	var scene := await _open("res://src/game/scenes/lobby/lobby.tscn")
	var window: FriendsWindow = scene.friends_window
	scene.online_events.ev_social.emit({"friends": [{"id": "owner", "name": "А", "state": 0}],
		"companies": [{"id": "company", "code": "ABC123", "name": "Клуб", "members": ["owner", "guest"]}],
		"company_online": ["guest"]})
	scene.get_node("Column/Frame/Dock/Friends").pressed.emit()
	window.tabs.ev_selected.emit(1)
	await _layout()
	expect(not scene.online_badge.visible and window.online_count == 0, "company member is not added to friends")
	var invites := []
	window.ev_gather_company.connect(func(id: String, ids: Array) -> void: invites.append([id, ids]))
	var button := window.list.find_child("Invite", true, false) as Button
	expect(button != null, "gather while owner offline")
	if button != null:
		button.pressed.emit()
	expect_eq(invites, [["company", ["guest"]]], "invite other participant only")
	scene.online_events.ev_friend_presence.emit("guest", false)
	expect(window.list.find_child("Invite", true, false) == null, "last participant left")
	scene.online_events.ev_friend_presence.emit("guest", true)
	expect(window.list.find_child("Invite", true, false) != null, "participant reconnected")
	scene.online_events.ev_friend_presence.emit("", false)
	expect(window.list.find_child("Invite", true, false) == null, "socket cleared")
	await _close(scene)


func test_company_management_rights_and_confirmation() -> void:
	var scene := await _open("res://src/game/scenes/lobby/lobby.tscn")
	var ui = scene.company_controls
	var group := {"id":"g", "name":"Клуб", "code":"ABC123", "owner":"a", "members":["b"], "revision":3}
	var social := {"company_names":{"b":"Друг"}, "companies":[group],
		"friends":[{"id":"b", "name":"Друг"}, {"id":"c", "name":"Маша"}, {"id":"d", "name":"Макс", "state":1}]}
	var calls := []
	ui.ev_edit.connect(func(request: Dictionary) -> void: calls.append(request))
	ui.open(group.merged({"members":["b","c","d","e","f"]}, true), social, "a")
	expect(not ui.panel.primary_button.visible, "six including owner disables additions")
	ui.open(group, social, "a")
	ui.panel.primary_button.pressed.emit()
	expect_eq(ui.rows.get_child_count(), 1, "only confirmed friends outside group")
	ui.rows.get_child(0).pressed.emit()
	expect(calls.is_empty(), "selecting a friend waits for confirmation")
	ui.panel.primary_button.pressed.emit()
	ui.panel.primary_button.pressed.emit()
	expect_eq(calls, [{"action":"add", "target":"c", "company_id":"g", "revision":3}], "one versioned edit")
	ui.open(group, social, "a")
	ui.panel.secondary_button.pressed.emit()
	ui.rows.get_child(0).pressed.emit()
	ui.panel.secondary_button.pressed.emit()
	expect_eq(calls.size(), 1, "transfer cancelled")
	ui.get_node("Rename").pressed.emit()
	ui.edit.text = "   "
	ui.panel.primary_button.pressed.emit()
	expect(ui.panel.visible and calls.size() == 1, "empty name stays local")
	ui.check_revision({"companies":[group.merged({"revision":4}, true)]})
	expect(not ui.panel.visible, "new revision invalidates stale controls")
	ui.open(group, social, "guest")
	expect(not ui.panel.primary_button.visible and not ui.get_node("Rename").visible, "member has no owner controls")
	ui.panel.secondary_button.pressed.emit()
	ui.panel.primary_button.pressed.emit()
	expect_eq(calls.back().action, "leave", "member can leave")
	ui.open(group.merged({"members":[]}, true), social, "a")
	ui.panel.secondary_button.pressed.emit()
	ui.panel.primary_button.pressed.emit()
	expect_eq(calls.back().action, "close", "last member can close group")
	await _close(scene)


func test_live_company_tables() -> void:
	var scene := await _open("res://src/game/scenes/lobby/lobby.tscn")
	var opened := []
	var capture := func(id: String) -> void: opened.append(id)
	scene.online_events.ev_open_game.connect(capture)
	var table := {"name":"Вечерняя компания длинное имя", "match_id":"live", "avatars":[0,1,2], "seats":3, "size":6, "join":true}
	scene._show_tables([table])
	await _layout()
	var row: Button = scene.live_tables.get_child(1)
	expect_eq(row.get_node("Row/Action").text, "За стол", "free seats")
	expect(row.get_node("Row/Action").get_global_rect().end.x <= 720, "fits phone")
	row.pressed.emit()
	expect_eq(opened, ["live"], "opens current match")
	table.join = false
	scene._show_tables([table])
	expect_eq(scene.live_tables.get_child(1).get_node("Row/Action").text, "Смотреть", "playing")
	scene._show_tables([])
	expect(not scene.live_tables.visible, "closed rooms disappear")
	scene.online_events.ev_open_game.disconnect(capture)
	await _close(scene)
