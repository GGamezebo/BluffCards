extends "res://tests/e2e/dev_tools_smoke.gd"

## Earned reactions live, against a LOCAL server with BC_DEV=1. Two copies meet at one quick table:
## --role=owner (level 1: the server refuses the locked ones; then level 10 right at the table: phrase, emotion, cake with
## its aim, a cancelled aim, the anti-spam, a lost connection) and --role=witness (owns nothing, sees all, then mutes).
##   godot --path . --script res://tests/e2e/reactions_smoke.gd -- --role=owner --profile=a1 --shots=<dir>
## Set BLUFF_NAKAMA_HOST=127.0.0.1 first: online_local.tres points to the test host.

## The server lets a reaction through every 3 s, three in 10 s.
const PAUSE := 3.6
const NEW := [["phrase", 8], ["emoji", 8], ["throw", 5]]

var _table: Node
var _view: TableView = load("res://src/common/table_view.tres")
var _errors: Array[String] = []
var _got: Array[String] = []
var _hits := 0


func _run() -> void:
	_started_ms = Time.get_ticks_msec()
	DisplayServer.window_set_size(Vector2i(390, 844))
	_main = (load("res://main.tscn") as PackedScene).instantiate()
	root.add_child(_main)
	current_scene = _main
	_lobby = await _wait_scene("Lobby")
	await _wait(func() -> bool: return _profile.signed_in, "sign in")
	var online: OnlineEvents = _lobby.online_events
	online.ev_mark_visited.emit()
	online.ev_lesson_done.emit()
	await create_timer(1.0).timeout
	if _lobby.name_dialog.visible:
		_lobby.name_dialog.close_button.pressed.emit()
	_check(_profile.level == 1 and _profile.level_items.is_empty(), "a new account owns nothing")
	if not "--role=owner" in OS.get_cmdline_user_args():
		await create_timer(2.5).timeout # Two at the same moment open two tables.
	_lobby.home_window.quick_cards[0].play_button.pressed.emit()
	await _sit(await _wait_scene("Table", 90.0))
	await _wait(func() -> bool: return _view.phase() == "playing" and not _table.get("_busy"), "the deal", 60.0)
	if "--role=owner" in OS.get_cmdline_user_args():
		await _owner(online)
	else:
		await _witness()
	_main.queue_free()
	await create_timer(0.5).timeout
	print("[e2e] OK" if _bad == 0 else "[e2e] FAIL")
	quit(0 if _bad == 0 else 1)


func _sit(table: Node) -> void:
	if table == _table:
		return # A short loss of the connection keeps the table.
	_table = table
	table.match_events.ev_error.connect(func(code: String) -> void: _errors.append(code))
	table.match_events.ev_reaction.connect(func(data: Dictionary) -> void: _got.append("%s:%d:%d" % [data.get("kind"), int(data.get("id")), int(data.get("seat"))]))
	table.reaction_fx.ev_throw_hit.connect(func(id: int, _target: int) -> void: _hits += int(id == 5))


## A person at the same table: bots carry the same look, so the witness is told by its name.
func _rival() -> int:
	for seat in _table.get("_seat_nodes"):
		if str(_view.seat(seat).get("name", "")) == _arg("rival"):
			return seat
	return int(_table.get("_seat_nodes").keys()[0])


func _arg(what: String) -> String:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--%s=" % what):
			return a.get_slice("=", 1)
	return ""


func _mine(kind: String, id: int) -> int:
	return _got.count("%s:%d:%d" % [kind, id, _view.me()])


func _owner(online: OnlineEvents) -> void:
	# Past the client's own check, as a changed client would do.
	for item: Array in NEW:
		_table.match_events.ev_intent.emit(MatchOps.REACT, {"kind": item[0], "id": item[1], "target": _rival() if item[0] == "throw" else -1})
		await create_timer(PAUSE).timeout
	_check(_errors.count("reaction_locked") == 3 and _got.filter(func(g: String) -> bool: return g.ends_with(":%d" % _view.me())).is_empty(), "three locked ones refused: %s" % [_errors])
	_check(not _table._may_react(ReactionUsage.key("throw", 5)), "the client does not offer them")
	online.ev_dev.emit("level", 10)
	await _wait(func() -> bool: return _profile.owns("throw:cake"), "level 10 at the table")
	var items := _profile.level_items.size()
	_check(items == 6, "all six prizes at once: %d" % items)
	_table._open_reactions()
	await _frames(10)
	_shot("sheet")
	_table.reactions_sheet.scroll.scroll_vertical = 100000
	await _frames(10)
	_shot("sheet-catalog")
	_table.reactions_sheet.hide()
	_table._send_reaction("phrase", 8, -1)
	await create_timer(0.7).timeout
	_shot("phrase")
	_table._send_reaction("emoji", 8, -1)
	await create_timer(0.2).timeout
	_check(_mine("emoji", 8) == 0, "too soon: not sent")
	await create_timer(PAUSE).timeout
	_table._send_reaction("emoji", 8, -1)
	await create_timer(0.7).timeout
	_shot("wink")
	await create_timer(PAUSE).timeout
	_table._start_aim(5)
	await _frames(20)
	_shot("aim")
	_check(_table.reaction_aim.aiming(), "a cake is aimed")
	_table.reaction_aim.cancel()
	await create_timer(0.5).timeout
	_check(_mine("throw", 5) == 0, "a cancelled aim throws nothing")
	await _throw_cake()
	_check(_mine("phrase", 8) == 1 and _mine("emoji", 8) == 1 and _mine("throw", 5) == 1, "each came back once: %s" % [_got])
	online.ev_dev.emit("level", 10)
	await create_timer(3.0).timeout
	_check(_profile.level_items.size() == items, "a repeated grant doubles nothing")
	# The witness has muted by now.
	await create_timer(4.0).timeout
	await _throw_cake()
	_check(_mine("throw", 5) == 2, "the second cake is sent")
	(load("res://src/features/online/online_link.tres") as OnlineLink).socket.close()
	await create_timer(4.0).timeout
	await _sit(await _wait_scene("Table", 30.0))
	await _wait(func() -> bool: return _view.phase() == "playing" and not _table.get("_busy"), "back at the table")
	_table._send_reaction("emoji", 8, -1)
	await create_timer(1.5).timeout
	_check(_mine("emoji", 8) == 2, "after a reconnect the right is still there: %s" % [_got])
	_shot("reconnected")


func _throw_cake() -> void:
	_table._start_aim(5)
	await _frames(5)
	_table.reaction_aim._aim(_rival())
	for i in 12:
		await create_timer(0.1).timeout
		_shot("cake-%02d" % i)
	await create_timer(PAUSE - 1.2).timeout


func _witness() -> void:
	await _wait(func() -> bool: return _got.any(func(g: String) -> bool: return g.begins_with("phrase:8")), "the phrase of the other", 90.0)
	await create_timer(0.5).timeout
	_shot("phrase")
	await _wait(func() -> bool: return _got.any(func(g: String) -> bool: return g.begins_with("emoji:8")), "the wink", 30.0)
	await create_timer(0.6).timeout
	_shot("wink")
	await _wait(func() -> bool: return _got.any(func(g: String) -> bool: return g.begins_with("throw:5")), "the cake", 30.0)
	for i in 12:
		await create_timer(0.1).timeout
		_shot("cake-%02d" % i)
	await create_timer(0.8).timeout
	_check(_hits == 1 and not _profile.owns("throw:cake"), "seen by one who does not own it")
	var seat := int(_got.back().get_slice(":", 2))
	_table._card_id = str(_view.seat(seat).get("id", ""))
	_table._toggle_mute()
	var before := _got.size()
	await _wait(func() -> bool: return _got.size() > before and _got.slice(before).any(func(g: String) -> bool: return g.begins_with("throw:5")), "the second cake", 40.0)
	await create_timer(2.0).timeout
	_check(_hits == 1, "muted: the second one is not shown")
