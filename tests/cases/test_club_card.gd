extends TestCase

## The club card over the table (what it shows, its actions, layers and when it goes away), the friend
## request and the chosen title against late, lost and refused answers. No server.

const Sync := preload("res://tests/cases/test_history_sync.gd")
const TABLE := "res://src/game/scenes/table/table.tscn"

var _sent: Array = []
var _seen: Dictionary = {}
## The number of the last relation question per user id (`ev_load_relation`).
var _asks: Dictionary = {}


func _open(kind: String = "public", change: Callable = Callable(), dimensions := Vector2i(720, 1280)) -> Node:
	var viewport := SubViewport.new()
	viewport.size = dimensions
	tree.root.add_child(viewport)
	var scene: Node = load(TABLE).instantiate()
	scene.online_events = OnlineEvents.new()
	scene.match_events = MatchEvents.new()
	scene.table_view = TableView.new()
	viewport.add_child(scene)
	scene.initialize(scene._default_data())
	_sent.clear()
	var events: OnlineEvents = scene.online_events
	events.ev_add_friend.connect(func(id: String) -> void: _sent.append("add " + id))
	_asks.clear()
	events.ev_load_relation.connect(func(id: String, ask: int) -> void:
		_sent.append("ask " + id)
		_asks[id] = ask)
	events.ev_report.connect(func(id: String, reason: String, block: bool, seen: Dictionary) -> void:
		_sent.append("report %s %s %s" % [id, reason, block])
		_seen = seen)
	events.ev_toast.connect(func(text: String) -> void: _sent.append("toast " + text))
	var view: Dictionary = _view(scene, 2)
	view["kind"] = kind
	if change.is_valid():
		change.call(view)
	_show(scene, view)
	await _settle()
	return scene


## The demo table with this seat to move.
func _view(scene: Node, actor: int) -> Dictionary:
	var view: Dictionary = scene.demo_view.data.duplicate(true)
	view["deal"]["actor"] = actor
	return view


func _show(scene: Node, view: Dictionary) -> void:
	scene.table_view.set_view(view)
	scene.match_events.ev_view.emit(view.duplicate(true), [])


func _settle() -> void:
	for i in 4:
		await tree.process_frame


func _close(scene: Node) -> void:
	scene.deinit()
	scene.get_parent().queue_free()
	await tree.process_frame


func _cancel(scene: Node) -> void:
	for pressed in [true, false]:
		var key := InputEventAction.new()
		key.action = &"ui_cancel"
		key.pressed = pressed
		scene.get_viewport().push_input(key)


func _tap(scene: Node, at: Vector2) -> void:
	for pressed in [true, false]:
		var click := InputEventMouseButton.new()
		click.button_index = MOUSE_BUTTON_LEFT
		click.pressed = pressed
		click.position = at
		click.global_position = at
		scene.get_viewport().push_input(click, true)


func test_card_shows_what_is_known_and_no_empty_rows() -> void:
	var scene := await _open("public", func(view: Dictionary) -> void:
		view["seats"][1].merge({"level": 100, "title": "virtuoso", "name": "Александра Великол", "minus": range(13)}, true))
	var card: ClubCard = scene.club_card
	scene._open_player(1)
	await _settle()
	expect(card.visible and card.honor_label.visible and card.level_row.visible and card.minus_row.visible, "all rows")
	expect_eq([card.honor_label.text, card.level_label.text, card.respect_label.text, card.cards_label.text, card.minus_label.text],
		["Виртуоз", "100", "12", "5", "−13"], "the look and the numbers of the table")
	expect(card.minus_divider.visible, "a line between the cards and the minuses")
	expect(not card.number_label.visible, "no member number yet: no empty place")
	expect_eq(card.name_label.get_visible_line_count(), 2, "a long name takes two lines")
	var screen := Rect2(Vector2.ZERO, scene.get_viewport().size)
	expect(screen.encloses(card.panel.get_global_rect()), "fits the smallest phone")
	expect(card.panel.get_global_rect().end.y < scene.bottom_bar.get_global_rect().position.y, "the bar with the timer stays in sight")
	for button: Button in [card.friend_button, card.reactions_button, card.menu_button, card.close_button]:
		var rect := button.get_global_rect()
		expect(rect.size.x >= 88.0 and rect.size.y >= 88.0, "touch size of %s" % button.name)
		for other: Button in [card.friend_button, card.reactions_button, card.menu_button, card.close_button]:
			expect(other == button or not rect.intersects(other.get_global_rect()), "touch zones apart")
	card.close()
	# An old server: no level, no title; an unknown title of a newer one is not shown either.
	scene._open_player(2)
	expect(not card.honor_label.visible and not card.level_row.visible and not card.minus_row.visible and not card.minus_divider.visible, "no empty rows")
	expect(card.friend_button.visible and not card.friend_button.disabled, "the actions work")
	var view := _view(scene, 2)
	view["seats"][2]["title"] = "of the future"
	view["seats"][2]["minus"] = [3]
	view["seats"][2]["cards"] = 1
	_show(scene, view)
	expect(not card.honor_label.visible, "a title this version does not know")
	expect_eq([card.cards_label.text, card.minus_label.text, card.minus_divider.visible], ["1", "−1", true], "an open card follows the table")
	expect_eq(_sent.filter(func(s: String) -> bool: return s.begins_with("ask")), ["ask u1", "ask u2"], "the relation is asked once per opening, not per move")
	await _close(scene)


func test_member_number_only_when_there_is_one() -> void:
	var stage := await _alone()
	var card: ClubCard = stage[1]
	card.show_player({"name": "Маша", "number": "004 728"})
	expect(card.number_label.visible and card.number_label.text.contains("004 728"), "shown as given")
	card.show_player({"name": "Маша"})
	expect(not card.number_label.visible, "no number: the line is gone")
	(stage[0] as Node).queue_free()
	await tree.process_frame


## The card by itself with a lean of its own: [viewport, card, tilt].
func _alone() -> Array:
	var viewport := SubViewport.new()
	viewport.size = Vector2i(720, 1558)
	tree.root.add_child(viewport)
	var card: ClubCard = load("res://src/ui/dialogs/club_card/club_card.tscn").instantiate()
	var tilt := Tilt.new()
	card.tilt = tilt
	card.hide()
	viewport.add_child(card)
	card.show_player({"name": "Маша", "avatar": 1, "title": "Виртуоз", "level": 18, "respect": 127, "cards": 2, "minus": 1})
	card.set_actions(true, true, true)
	return [viewport, card, tilt]


## The device held at this lean long enough for the smoothing to arrive.
func _lean(tilt: Tilt, to: Vector2) -> void:
	for i in 60:
		tilt.leaned(to, 0.1)


## Where the city is drawn, its shift included.
func _city_rect(card: ClubCard) -> Rect2:
	return Rect2(card.city.global_position + _city_offset(card), card.city.size)


func _city_offset(card: ClubCard) -> Vector2:
	return card.city.offset_transform_position if card.city.offset_transform_enabled else Vector2.ZERO


func test_only_the_city_follows_the_lean() -> void:
	var stage := await _alone()
	var card: ClubCard = stage[1]
	var tilt: Tilt = stage[2]
	card.open_card()
	await _settle()
	expect_eq(_city_offset(card), Vector2.ZERO, "held straight: the picture as it was drawn")
	expect(card.city_shift.x > 0.0 and card.city_shift.y > 0.0, "it has a path")
	await _settle()
	expect_eq(_city_offset(card), Vector2.ZERO, "no source: the city stands still")
	var still: Array[Control] = [card.panel, card.art, card.portrait, card.portrait.face, card.name_label, card.honor_label, card.level_label,
		card.respect_label, card.cards_label, card.minus_row, card.friend_button, card.reactions_button, card.menu_button, card.close_button]
	var places := still.map(func(c: Control) -> Rect2: return c.get_global_rect())
	for to: Vector2 in [Vector2.LEFT, Vector2.RIGHT, Vector2.UP, Vector2.DOWN, Vector2(1, 1).normalized(), Vector2(-9, 3)]:
		_lean(tilt, to)
		await _settle()
		var offset := _city_offset(card)
		expect((offset - -to.limit_length(1.0) * card.city_shift).length() < 0.1, "against the lean %s: %s" % [to, offset])
		expect(_city_rect(card).grow(0.1).encloses(card.art.get_global_rect()), "no gap at the edge at %s" % to)
		expect_eq(still.map(func(c: Control) -> Rect2: return c.get_global_rect()), places, "everything else stays at %s" % to)
		for c in still:
			expect(not c.offset_transform_enabled or c.offset_transform_position == Vector2.ZERO, "%s does not follow" % c.name)
	(stage[0] as Node).queue_free()
	await tree.process_frame


func test_the_lean_is_read_only_while_the_card_is_seen() -> void:
	var stage := await _alone()
	var card: ClubCard = stage[1]
	var tilt: Tilt = stage[2]
	await _settle()
	expect(not tilt.wanted, "a closed card reads no sensor")
	card.open_card()
	expect(tilt.wanted, "an open one does")
	_lean(tilt, Vector2.RIGHT)
	await _settle()
	card.close()
	expect(not tilt.wanted and not card.is_processing(), "closed: no more")
	expect((tilt.lean - Vector2.RIGHT).length() < 0.01, "the shared lean is not reset")
	# The lean goes on without the card; the next opening starts from it at once.
	_lean(tilt, Vector2.LEFT)
	card.open_card()
	await tree.process_frame
	await tree.process_frame
	expect((_city_offset(card) - Vector2(card.city_shift.x, 0.0)).length() < 0.1, "opened again with no jump")
	var menu := Control.new()
	tilt.watch(menu, true)
	card.close()
	expect(tilt.wanted, "another picture keeps its lean")
	card.open_card()
	tilt.watch(menu, false)
	menu.free()
	expect(tilt.wanted, "and the card its own")
	(stage[0] as Node).remove_child(card)
	expect(not tilt.wanted, "out of the tree: no more")
	card.free()
	(stage[0] as Node).queue_free()
	await tree.process_frame


func test_actions_by_kind_of_table() -> void:
	for kind: String in ["public", "friends", "lesson"]:
		var scene := await _open(kind)
		var card: ClubCard = scene.club_card
		scene._open_player(1)
		expect_eq([card.friend_button.visible, card.reactions_button.visible, card.menu_button.visible],
			[kind != "lesson", true, kind == "public"], kind)
		await _close(scene)
	var room := await _open("friends", func(view: Dictionary) -> void: view["seats"][1]["bot"] = true)
	room._open_player(1)
	expect(not room.club_card.friend_button.visible and room.club_card.reactions_button.visible and _sent.is_empty(), "no friendship with a named bot")
	await _close(room)
	var watch := await _open("public", func(view: Dictionary) -> void: view.merge({"me": -1, "own": 0}, true))
	watch._open_player(0)
	expect(watch.club_card.visible and not watch.club_card.actions.visible and not watch.club_card.menu_button.visible, "my former seat: a look, no actions")
	watch._open_player(1)
	expect(watch.club_card.friend_button.visible and watch.club_card.menu_button.visible, "the others as usual")
	await _close(watch)


func test_friend_request_once_and_by_the_real_state() -> void:
	var scene := await _open()
	var card: ClubCard = scene.club_card
	var events: OnlineEvents = scene.online_events
	scene._open_player(1)
	events.ev_relation.emit("u1", "none", _asks["u1"])
	card.friend_button.pressed.emit()
	card.friend_button.pressed.emit()
	expect_eq(_sent, ["ask u1", "add u1"], "two taps, one request")
	expect(card.friend_button.disabled and card.friend_label.text == "В друзья", "nothing promised before the answer")
	# Another player's card while the request of the first is on its way.
	card.close()
	scene._open_player(2)
	expect(not card.friend_button.disabled, "B is free")
	events.ev_friend_answer.emit("u1", "sent")
	expect_eq([card.friend_label.text, card.friend_button.disabled], ["В друзья", false], "the answer about A does not touch B")
	events.ev_relation.emit("u2", "incoming", _asks["u2"])
	expect_eq([card.friend_label.text, card.friend_button.disabled], ["Принять", false], "their request")
	card.friend_button.pressed.emit()
	events.ev_friend_answer.emit("u2", "friend")
	expect_eq([card.friend_label.text, card.friend_button.disabled], ["В друзьях", true], "friends")
	card.close()
	scene._open_player(1)
	expect_eq([card.friend_label.text.replace("\n", " "), card.friend_button.disabled], ["Заявка отправлена", true], "remembered")
	# A refusal or a timeout: say so and let try again.
	card.close()
	_sent.clear()
	scene._open_player(3)
	card.friend_button.pressed.emit()
	events.ev_relation.emit("u3", "none", _asks["u3"])
	expect(card.friend_button.disabled, "an older question does not unlock the button")
	events.ev_friend_answer.emit("u3", "")
	expect(not card.friend_button.disabled and _sent.back() == "toast Не получилось. Попробуйте ещё раз", "may be tried again")
	card.friend_button.pressed.emit()
	expect_eq(_sent.count("add u3"), 2, "a second try")
	card.close()
	events.ev_friend_answer.emit("u3", "sent")
	events.ev_relation.emit("u3", "sent", _asks["u3"])
	expect(not card.visible, "a late answer opens nothing")
	await _close(scene)
	events.ev_friend_answer.emit("u3", "sent")


func test_a_stale_relation_answer_changes_nothing() -> void:
	var scene := await _open()
	var card: ClubCard = scene.club_card
	var events: OnlineEvents = scene.online_events
	# The question of the opening is still on its way when the request is sent and answered.
	scene._open_player(1)
	var first: int = _asks["u1"]
	card.friend_button.pressed.emit()
	events.ev_friend_answer.emit("u1", "sent")
	events.ev_relation.emit("u1", "none", first)
	expect_eq([card.friend_label.text.replace("\n", " "), card.friend_button.disabled], ["Заявка отправлена", true],
		"an answer asked before the request does not undo it")
	card.close()
	scene._open_player(1)
	expect_eq([card.friend_label.text.replace("\n", " "), card.friend_button.disabled], ["Заявка отправлена", true],
		"reopened: the request is remembered")
	events.ev_relation.emit("u1", "none", first)
	expect(card.friend_button.disabled, "still stale after reopening")
	# Two openings in a row, their answers out of order: only the newest counts.
	card.close()
	scene._open_player(2)
	var older: int = _asks["u2"]
	card.close()
	scene._open_player(2)
	var newer: int = _asks["u2"]
	expect(newer > older, "each opening asks anew")
	events.ev_relation.emit("u2", "friend", newer)
	events.ev_relation.emit("u2", "none", older)
	expect_eq([card.friend_label.text, card.friend_button.disabled], ["В друзьях", true], "the older answer comes late and is dropped")
	events.ev_relation.emit("u2", "none", newer)
	expect_eq(card.friend_label.text, "В друзьях", "an answer counts once")
	await _close(scene)


func test_reactions_switch_hides_only_this_player() -> void:
	for kind: String in ["public", "friends", "lesson"]:
		var scene := await _open(kind)
		var card: ClubCard = scene.club_card
		scene._open_player(1)
		card.reactions_button.pressed.emit()
		expect(card.visible and card.reactions_icon.texture == card.icon_sound and card.reactions_label.text == "Включить" and card.reactions_button.accessibility_name.begins_with("Включить"), "off, the icon and the words say so")
		expect_eq(scene._muted, ["u1"] as Array[String], "only this player")
		card.close()
		scene.match_events.ev_reaction.emit({"seat": 1, "kind": "phrase", "id": 0, "target": -1})
		scene.match_events.ev_reaction.emit({"seat": 2, "kind": "phrase", "id": 0, "target": -1})
		expect_eq([scene._seat_nodes[1]._bubble_token, scene._seat_nodes[2]._bubble_token > 0], [0, true], "only the silenced one is not shown")
		scene._open_player(2)
		expect(card.reactions_icon.texture == card.icon_mute and card.reactions_label.text == "Приглушить", "the others are heard")
		card.close()
		scene._open_player(1)
		expect(card.muted, "remembered")
		card.reactions_button.pressed.emit()
		expect(scene._muted.is_empty() and card.reactions_icon.texture == card.icon_mute, "back on")
		await _close(scene)


func test_moderation_layers_and_back() -> void:
	var scene := await _open()
	var card: ClubCard = scene.club_card
	scene._open_player(1)
	_sent.clear()
	var report := card.report_dialog
	card.menu_button.pressed.emit()
	expect(report.visible and report.primary_button.disabled, "«⋯»: a report, nothing to send without a reason")
	report.primary_button.pressed.emit()
	expect(report.visible and _sent.is_empty(), "no reason, no report")
	_cancel(scene)
	expect(not report.visible and card.visible and not scene.menu_dialog.visible, "back: the card")
	card.menu_button.pressed.emit()
	_choose(card.report_reasons[0])
	card.block_check.button_pressed = true
	expect(card.block_mark.visible and not report.primary_button.disabled, "a reason and the mark")
	report.secondary_button.pressed.emit()
	expect(card.visible and _sent.is_empty(), "cancelled: nothing sent")
	card.menu_button.pressed.emit()
	expect(report.primary_button.disabled and not card.block_check.button_pressed and not card.block_mark.visible, "opened again: a clean sheet")
	expect(card.report_reasons.all(func(reason: Button) -> bool: return not reason.button_pressed), "no reason left from the last time")
	_choose(card.report_reasons[0])
	_choose(card.report_reasons[1])
	expect(not card.report_reasons[0].button_pressed, "one reason at a time")
	report.primary_button.pressed.emit()
	card.menu_button.pressed.emit()
	_choose(card.report_reasons[2])
	card.block_check.button_pressed = true
	report.primary_button.pressed.emit()
	expect_eq(_sent, ["report u1 Играют в сговоре false", "report u1 Другое true"], "each once, no success told by the table")
	var seat: Dictionary = scene.table_view.seat(1)
	expect_eq([_seen.get("name"), _seen.get("avatar")], [seat["name"], seat["avatar"]], "with the name and the face of the table")
	expect(card.visible and scene.is_inside_tree(), "the game goes on")
	_cancel(scene)
	expect(not card.visible and not scene.menu_dialog.visible, "back closes the card and does not open the way out")
	_cancel(scene)
	expect(scene.menu_dialog.visible, "the next one is the table's")
	await _close(scene)


func _choose(reason: Button) -> void:
	reason.button_pressed = true
	reason.pressed.emit()


func test_mashas_plate_waits_for_the_card() -> void:
	var scene := await _open("public", func(view: Dictionary) -> void:
		view["mode"] = "quick"
		view["completed_games"] = 0)
	var card: ClubCard = scene.club_card
	var help: FirstGames = scene.first_games
	await _wait(help.plate_delay_sec + 0.2)
	if help.plate.visible:
		# The plate about the clock of the very first game: let it go first.
		_dismiss(help)
	scene._open_player(1)
	await _settle()
	help.tell_four(3, true)
	await _wait(0.3)
	expect(card.visible and not help.plate.visible, "the plate does not cover the open card")
	expect(not help.is_talking(), "the table does not wait for a plate it cannot show")
	card.close()
	await _wait(0.3)
	expect(help.plate.visible and help.is_talking(), "the plate comes once the card is gone")
	_dismiss(help)
	# A card opened in the pause before a plate sends it back in line.
	help._say(help.their_four_plate, {}, 0.2)
	scene._open_player(1)
	await _wait(0.4)
	expect(card.visible and not help.plate.visible and not help.is_talking(), "the pause ends under the card: it waits")
	card.close()
	await _wait(0.4)
	expect(help.plate.visible, "and comes after it")
	_dismiss(help)
	await _close(scene)


## The plate goes at once, as after a tap.
func _dismiss(help: FirstGames) -> void:
	help.plate._stop()
	help.plate.hide()
	help.plate.ev_closed.emit(0)


func _wait(sec: float) -> void:
	await tree.create_timer(sec).timeout
	await _settle()


func test_tap_outside_closes_and_reaches_nothing() -> void:
	var scene := await _open("public", func(view: Dictionary) -> void: view["deal"]["actor"] = 0)
	var card: ClubCard = scene.club_card
	scene._open_player(1)
	await _settle()
	expect(card.visible, "during my own move the card may be opened")
	var under: Vector2 = scene.hand.get_global_rect().get_center()
	under.y = maxf(under.y, card.panel.get_global_rect().end.y + 30.0)
	_tap(scene, card.panel.get_global_rect().get_center())
	expect(card.visible, "a tap on the card itself")
	_tap(scene, under)
	await _settle()
	expect(not card.visible and scene._selected.is_empty(), "closed, no card of the hand taken")
	await _close(scene)


func test_my_move_the_end_and_a_lost_connection_take_the_card_away() -> void:
	var scene := await _open()
	var card: ClubCard = scene.club_card
	scene._open_player(1)
	card.menu_button.pressed.emit()
	_sent.clear()
	_show(scene, _view(scene, 3))
	expect(card.visible, "somebody else's move")
	_show(scene, _view(scene, 0))
	expect(not card.visible and not card.report_dialog.visible and _sent.is_empty(), "my move: all layers gone, nothing sent")
	scene._open_player(1)
	expect(card.visible and not card.report_dialog.visible, "opened again it is only the card")
	_show(scene, _view(scene, 0))
	expect(card.visible, "a repeated view of the same move leaves it")
	scene.match_events.ev_connection.emit(false)
	expect(not card.visible and scene.offline_dialog.visible, "connection lost")
	scene.match_events.ev_connection.emit(true)
	var view := _view(scene, 2)
	_show(scene, view)
	scene._open_player(1)
	view["seats"][1]["id"] = "another"
	_show(scene, view)
	expect(not card.visible, "another player on that seat")
	scene._open_player(1)
	scene.match_events.ev_finish_table.emit()
	expect(not card.visible, "the end of the game")
	await _close(scene)


func _online() -> Node:
	return Sync.new()._online()


func test_online_tells_the_real_relation() -> void:
	var online := _online()
	var client: Sync.FakeClient = online._client
	var told: Array = []
	online.online_events.ev_friend_answer.connect(func(id: String, state: String) -> void: told.append([id, state]))
	online.online_events.ev_toast.connect(func(text: String) -> void: told.append(text))
	online._on_add_friend("a")
	online._on_add_friend("a")
	expect_eq(client.waiting("bc_add_friend").size(), 1, "one request for two taps")
	expect_eq(client.waiting("bc_add_friend")[0].payload, {"user_id": "a"}, "to the right player")
	client.answer("bc_add_friend", {"ok": true, "state": "sent"})
	expect_eq(told, [["a", "sent"]], "the state of the server")
	told.clear()
	online._on_add_friend("b")
	client.last_error = "timeout"
	client.answer("bc_add_friend", {"error": "offline"})
	expect_eq(told, [], "a lost answer proves nothing")
	client.answer("bc_relation", {"state": "sent"})
	expect_eq(told, [["b", "sent"]], "read again: it had arrived")
	told.clear()
	online._on_add_friend("c")
	client.answer("bc_add_friend", {"error": "busy"})
	client.answer("bc_relation", {"state": "none"})
	expect_eq(told, [["c", ""]], "a refusal is no success")
	told.clear()
	# An older server: «ok» without a state, no bc_relation.
	online._on_add_friend("d")
	client.answer("bc_add_friend", {"ok": true})
	client.last_error = "RPC function not found"
	client.answer("bc_relation", {"error": "offline"})
	client.answer("bc_social", {"friends": [{"id": "x", "state": 0}, {"id": "d", "state": 1}]})
	expect_eq(told, [["d", "sent"]], "its list of friends tells")
	told.clear()
	client.last_error = ""
	online._on_add_friend("e")
	online._epoch += 1
	client.answer("bc_add_friend", {"ok": true, "state": "sent"})
	expect_eq(told, [["e", ""]], "an answer for another account unlocks and promises nothing")
	told.clear()
	online.online_events.ev_relation.connect(func(id: String, state: String, ask: int) -> void: told.append([id, state, ask]))
	online._on_load_relation("a", 7)
	client.answer("bc_relation", {"state": "friend"})
	expect_eq(told, [["a", "friend", 7]], "the answer carries the number of its question")
	told.clear()
	online._on_report("a", "Другое", true, {"name": "Аня", "avatar": 4})
	expect_eq(client.waiting("bc_report")[0].payload, {"user_id": "a", "reason": "Другое", "block": true, "name": "Аня", "avatar": 4}, "one request for both")
	client.answer("bc_report", {"error": "offline"})
	expect_eq(told, ["Не удалось отправить жалобу"], "a failure is told as a failure")
	online._on_report("a", "Другое", false, {})
	client.answer("bc_report", {"ok": true})
	expect_eq(told.back(), "Жалоба отправлена", "success only after the answer")
	online._on_report("a", "Другое", true, {})
	client.answer("bc_report", {"ok": true})
	expect_eq(told.back(), "Жалоба отправлена, игрок заблокирован", "the block is told too")
	told.clear()
	online.online_events.ev_blocked.connect(func(data: Dictionary) -> void: told.append(data))
	online.online_events.ev_unblocked.connect(func(id: String, done: bool) -> void: told.append([id, done]))
	online._on_load_blocked()
	client.answer("bc_blocked", {"players": []})
	online._on_unblock("a")
	client.answer("bc_unblock", {"error": "offline"})
	online._on_unblock("a")
	client.answer("bc_unblock", {"ok": true})
	expect_eq(told, [{"players": []}, ["a", false], "Не удалось разблокировать игрока", ["a", true], "Игрок разблокирован"], "the list and the way back")
	told.clear()
	online._on_load_blocked()
	online._epoch += 1
	client.answer("bc_blocked", {"players": []})
	expect_eq(told, [], "the list of another account is dropped")
	online.free()


const ITEMS := [{"level": 2, "kind": "title", "id": "guest"}, {"level": 5, "kind": "title", "id": "regular"}, {"level": 5, "kind": "frame", "id": "x"}]


func test_title_is_chosen_by_the_servers_word() -> void:
	var online := _online()
	var client: Sync.FakeClient = online._client
	var profile: PlayerProfile = online.profile
	var told: Array = []
	online.online_events.ev_title_saved.connect(func() -> void: told.append("saved"))
	online.online_events.ev_title_failed.connect(func() -> void: told.append("failed"))
	online._refresh_profile()
	client.answer("bc_profile", {"user_id": "u", "level_items": ITEMS, "title": "regular", "title_auto": true})
	expect_eq([profile.club_title(), profile.owned_titles()], ["Завсегдатай", ["regular", "guest"]], "the eldest by itself")
	online._refresh_profile() # Asked before the choice: its answer is out of date.
	online._on_set_title("guest")
	expect_eq(profile.club_title(), "Завсегдатай", "not before the answer")
	client.answer("bc_set_title", {"title": "guest"})
	expect_eq([profile.club_title(), told], ["Званый гость", ["saved"]], "the choice")
	client.answer("bc_profile", {"user_id": "u", "level_items": ITEMS, "title": "regular", "title_auto": true})
	expect_eq(profile.club_title(), "Званый гость", "a late profile does not bring the old one back")
	online._on_set_title("")
	client.answer("bc_set_title", {"error": "busy"})
	expect_eq([profile.club_title(), told.back()], ["Званый гость", "failed"], "a refusal keeps it")
	client.answer("bc_profile", {"user_id": "u", "level_items": ITEMS, "title": "", "title_auto": false})
	expect_eq([profile.club_title(), profile.shown_title()], ["", ""], "saved with the answer lost: the profile tells")
	online._on_set_title("guest")
	online._epoch += 1
	client.answer("bc_set_title", {"title": "guest"})
	expect_eq([profile.shown_title(), told.back()], ["", "failed"], "nothing of one account goes to another")
	online.free()


func test_character_is_chosen_by_the_servers_word() -> void:
	var online := _online()
	var client: Sync.FakeClient = online._client
	var profile: PlayerProfile = online.profile
	var told: Array = []
	var request := RefCounted.new()
	online.online_events.ev_avatar_saved.connect(func(r: RefCounted) -> void: told.append("saved" if r == request else "wrong"))
	online.online_events.ev_avatar_failed.connect(func(r: RefCounted) -> void: told.append("failed" if r == request else "wrong"))
	online._refresh_profile()
	client.answer("bc_profile", {"user_id": "u", "avatar": 3})
	online._refresh_profile() # Asked before the choice: its answer is out of date.
	online._on_set_avatar(40, request)
	expect_eq(profile.avatar, 3, "not before the answer")
	client.answer("bc_set_avatar", {"avatar": 40})
	expect_eq([profile.avatar, told], [40, ["saved"]], "the choice")
	client.answer("bc_profile", {"user_id": "u", "avatar": 3})
	expect_eq(profile.avatar, 40, "a late profile does not bring the old one back")
	online._on_set_avatar(0, request)
	client.answer("bc_set_avatar", {"error": "busy"})
	expect_eq([profile.avatar, told.back()], [40, "failed"], "a refusal keeps it")
	client.answer("bc_profile", {"user_id": "u", "avatar": 0})
	expect_eq(profile.avatar, 0, "saved with the answer lost: the profile tells")
	online._on_set_avatar(7, request)
	online._epoch += 1
	client.answer("bc_set_avatar", {"avatar": 7})
	expect_eq([profile.avatar, told.back()], [0, "failed"], "nothing of one account goes to another")
	online.free()


func test_character_dialog_in_the_account() -> void:
	var viewport := SubViewport.new()
	viewport.size = Vector2i(720, 1280)
	tree.root.add_child(viewport)
	var lobby: Node = load("res://src/game/scenes/lobby/lobby.tscn").instantiate()
	lobby.online_events = OnlineEvents.new()
	lobby.profile = PlayerProfile.new()
	viewport.add_child(lobby)
	lobby.initialize(lobby._default_data())
	var asked: Array = []
	var attempts: Array[RefCounted] = []
	lobby.online_events.ev_set_avatar.connect(func(id: int, request: RefCounted) -> void:
		asked.append(id)
		attempts.append(request)
	)
	var profile: PlayerProfile = lobby.profile
	var account: AccountWindow = lobby.account_window
	var dialog: AvatarDialog = lobby.avatar_dialog
	var data := {"user_id": "u", "named": true, "visited": true, "lesson_done": true, "avatar": 60}
	profile.apply(data)
	lobby.window_stack.open_stacked_window(account)
	account.person_button.pressed.emit()
	await _settle()
	var tiles := dialog.grid.get_children()
	var chosen := func() -> Array: return tiles.filter(func(t: AvatarTile) -> bool: return t.mark.visible).map(func(t: AvatarTile) -> int: return t.avatar)
	expect_eq([tiles.size(), chosen.call()], [72, [60]], "every face, the mark at the own one")
	expect(dialog.scroll.get_global_rect().encloses((tiles[60] as Control).get_global_rect()), "the own one is in sight")
	expect(viewport.get_visible_rect().encloses(dialog.panel.get_global_rect()), "the window fits a low screen")
	expect(swipe_blockers(dialog.scroll).is_empty(), "a finger over the faces scrolls")
	(tiles[5] as AvatarTile).pressed.emit()
	expect_eq([asked, chosen.call()], [[], [5]], "a tap only tries it on")
	dialog.primary_button.pressed.emit()
	dialog.primary_button.pressed.emit()
	(tiles[9] as AvatarTile).pressed.emit()
	expect_eq([asked, chosen.call(), dialog.visible, dialog.primary_button.disabled], [[5], [5], true, true], "one request, waiting")
	lobby.online_events.ev_avatar_failed.emit(attempts.back())
	expect(dialog.visible and not dialog.primary_button.disabled, "may be tried again")
	dialog.primary_button.pressed.emit()
	data.avatar = 5
	profile.apply(data)
	lobby.online_events.ev_avatar_saved.emit(attempts.back())
	expect(not dialog.visible and account.visible, "saved, back at the profile")
	expect_eq([asked, account.art.portrait.portrait_id], [[5, 5], 5], "the profile shows the new face")
	account.person_button.pressed.emit()
	dialog.primary_button.pressed.emit()
	expect(not dialog.visible and asked.size() == 2, "the same face asks nothing")
	account.person_button.pressed.emit()
	(tiles[7] as AvatarTile).pressed.emit()
	dialog.primary_button.pressed.emit()
	var old := attempts.back() as RefCounted
	dialog.close_button.pressed.emit()
	account.person_button.pressed.emit()
	(tiles[9] as AvatarTile).pressed.emit()
	data.avatar = 7
	profile.apply(data)
	lobby.online_events.ev_avatar_saved.emit(old)
	expect(dialog.visible and chosen.call() == [9], "a late save leaves the new preview open")
	dialog.primary_button.pressed.emit()
	lobby.online_events.ev_avatar_failed.emit(old)
	expect(dialog.primary_button.disabled, "an old failure cannot unlock a newer save")
	lobby.online_events.ev_avatar_failed.emit(attempts.back())
	data.avatar = 9
	profile.apply(data)
	expect_eq(dialog.primary_button.text, dialog.tr("Готово"), "profile confirms a lost reply")
	dialog.primary_button.pressed.emit()
	expect(not dialog.visible and asked.size() == 4, "no duplicate save after refresh")
	account.person_button.pressed.emit()
	var back := InputEventAction.new()
	back.action = &"ui_cancel"
	back.pressed = true
	viewport.push_input(back)
	expect(not dialog.visible and account.visible, "Back closes the choice first, the profile stays")
	account.person_button.pressed.emit()
	profile.apply({"user_id": "other", "named": true})
	expect(not dialog.visible, "another account has its own")
	lobby.deinit()
	viewport.queue_free()
	await tree.process_frame


func test_title_dialog_in_the_account() -> void:
	var viewport := SubViewport.new()
	viewport.size = Vector2i(720, 1280)
	tree.root.add_child(viewport)
	var lobby: Node = load("res://src/game/scenes/lobby/lobby.tscn").instantiate()
	lobby.online_events = OnlineEvents.new()
	lobby.profile = PlayerProfile.new()
	viewport.add_child(lobby)
	lobby.initialize(lobby._default_data())
	var asked: Array = []
	lobby.online_events.ev_set_title.connect(func(id: String) -> void: asked.append(id))
	var profile: PlayerProfile = lobby.profile
	var account: AccountWindow = lobby.account_window
	var data := {"user_id": "u", "named": true, "visited": true, "lesson_done": true, "level_items": ITEMS}
	profile.apply(data)
	expect(account.title_button.visible and account.title_button.disabled, "an older server: seen, not changed")
	data.merge({"title": "regular", "title_auto": true})
	profile.apply(data)
	lobby.window_stack.open_stacked_window(account)
	account.title_button.pressed.emit()
	await _settle()
	var dialog: TitleDialog = lobby.title_dialog
	var tiles := dialog.content.get_children()
	expect_eq(tiles.map(func(t: Tile) -> Array: return [t.title, t.selected]), [["Завсегдатай", true], ["Званый гость", false], ["Без титула", false]], "owned ones and none, the mark at the shown one")
	(tiles[1] as Tile).pressed.emit()
	(tiles[2] as Tile).pressed.emit()
	expect_eq([asked, dialog.visible, (tiles[0] as Tile).disabled], [["guest"], true, true], "one request, waiting")
	lobby.online_events.ev_title_failed.emit()
	expect(dialog.visible and not (tiles[1] as Tile).disabled and (tiles[0] as Tile).badge == "✓", "may be tried again, the mark where it was")
	(tiles[2] as Tile).pressed.emit()
	data.merge({"title": "", "title_auto": false}, true)
	profile.apply(data)
	lobby.online_events.ev_title_saved.emit()
	expect(not dialog.visible, "saved")
	expect_eq([asked, account.title_label.text], [["guest", ""], "Без титула"], "taken off, the line stays to choose again")
	account.title_button.pressed.emit()
	profile.apply({"user_id": "other", "named": true, "level_items": []})
	expect(not dialog.visible and not account.title_button.visible, "another account has its own")
	lobby.deinit()
	viewport.queue_free()
	await tree.process_frame
