extends TestCase

## The screen a server view opens: the own seat plays, a player who left watches, a guest of a
## friends room who never had a seat waits in the room. Leaving the table asks first unless
## nothing is at stake.


func test_screen_of_a_view() -> void:
	var context: Node = load("res://src/game/scenes/match_session/match_session.tscn").instantiate()
	for case in [
		["public", "playing", 0, 0, "ev.open_table"],
		["public", "playing", -1, 0, "ev.open_watch"],
		["public", "finished", -1, 0, "ev.open_result"],
		["friends", "interlude", -1, 2, "ev.open_watch"],
		["friends", "playing", -1, -1, "ev.open_room"],
		["friends", "waiting", -1, 2, "ev.open_room"],
	]:
		var view := {"kind": case[0], "phase": case[1], "me": case[2], "own": case[3]}
		expect_eq(context.call("_screen_for", view), case[4], "screen of %s" % view)
	context.free()


func test_leave_asks_unless_nothing_is_at_stake() -> void:
	var viewport := SubViewport.new()
	viewport.size = Vector2i(720, 1280)
	tree.root.add_child(viewport)
	var table: Node = load("res://src/game/scenes/table/table.tscn").instantiate()
	viewport.add_child(table)
	table.initialize(table._default_data())
	var left: Array[String] = []
	table.match_events.ev_leave.connect(func(window: String) -> void: left.append(window))
	var view: Dictionary = table.table_view.data.duplicate(true)
	for case in [
		["quick", 0, -1, "forfeit", "Покинуть стол?"],
		["series", 0, -1, "surrender", "Сдаться?"],
		["series", 0, -1, "free", "Покинуть стол?"],
		["quick", 0, -1, "free", ""],
		["series", -1, 0, "free", ""],
	]:
		left.clear()
		table.table_view.data = view.merged({"mode": case[0], "me": case[1], "own": case[2], "leave": case[3]}, true)
		table._open_leave()
		var dialog := table.leave_dialog as ModalDialog
		var asked: String = dialog.title_label.text if dialog.visible else ""
		expect_eq(asked, case[4], "leave %s me=%d %s" % [case[0], case[1], case[3]])
		expect_eq(left.size(), 0 if dialog.visible else 1, "leaves at once only without a question")
		dialog.close()
	table.deinit()
	viewport.queue_free()
	await tree.process_frame
