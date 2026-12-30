extends TestCase

## «Игры» against late, lost and crossed answers of the server: the list, the badge, the seen marks and
## the free «Ещё раз». The real App/Online script with a client whose answers the test gives by hand.

const SEEN_PATH := "user://test_seen_games.cfg"


class Call:
	extends RefCounted
	signal answered(data: Dictionary)
	var rpc: String
	var payload: Dictionary


class FakeClient:
	extends OnlineClient
	## Requests still without an answer, oldest first.
	var calls: Array[Call] = []
	var forgotten := false

	func rpc_async(rpc_id: String, payload: Dictionary = {}) -> Dictionary:
		var call := Call.new()
		call.rpc = rpc_id
		call.payload = payload
		calls.append(call)
		return await call.answered

	func forget_device() -> void:
		forgotten = true

	func waiting(rpc_id: String) -> Array[Call]:
		var out: Array[Call] = []
		for call in calls:
			if call.rpc == rpc_id:
				out.append(call)
		return out

	## All but «Контракты дня», which every fresh profile asks for.
	func pending() -> int:
		return calls.size() - waiting("bc_contracts").size()

	## Answers the waiting request number `index` of this kind.
	func answer(rpc_id: String, data: Dictionary, index: int = 0) -> void:
		var call := waiting(rpc_id)[index]
		calls.erase(call)
		call.answered.emit(data)


class FakeLink:
	extends OnlineLink
	var up := true

	func is_online() -> bool:
		return up


var _lists: Array = []
var _failed: int = 0


func _forget_file() -> void:
	if FileAccess.file_exists(SEEN_PATH):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(SEEN_PATH))


## Never enters the tree and never connects.
func _online() -> Node:
	var online: Node = load("res://src/game/scenes/online/online.gd").new()
	online.online_events = OnlineEvents.new()
	online.online_link = FakeLink.new()
	online.profile = PlayerProfile.new()
	online.contracts = DailyContracts.new()
	online.notices = Notices.new()
	online.seen_path = SEEN_PATH
	online._log = LogChannel.new("online", load("res://src/common/log_settings.tres"))
	online._client = FakeClient.new()
	online._connecting = true
	_lists.clear()
	_failed = 0
	online.online_events.ev_games.connect(func(games: Array) -> void: _lists.append(games))
	online.online_events.ev_find_failed.connect(func() -> void: _failed += 1)
	return online


func _sign_in(online: Node, user_id: String, unseen: int) -> void:
	online._refresh_profile()
	online._client.answer("bc_profile", _profile(user_id, unseen))


func _profile(user_id: String, unseen: int) -> Dictionary:
	return {"user_id": user_id, "unseen_games": unseen, "named": true, "visited": true}


## Finished games by id, all waiting unseen.
func _games(ids: Array) -> Dictionary:
	return {"games": ids.map(func(id: String) -> Dictionary: return {"id": id, "state": "done", "seen": false})}


func _unseen_of(games: Array) -> Array:
	return games.filter(func(g: Dictionary) -> bool: return not g["seen"]).map(func(g: Dictionary) -> String: return g["id"])


func test_deleted_account_leaves_nothing() -> void:
	_forget_file()
	var online := _online()
	_sign_in(online, "u1", 2)
	online._on_game_seen("g1")
	online._refresh_profile()
	online._on_load_games()
	online._on_find_table("quick", 4, 0)
	online._on_delete_account()
	online._client.answer("bc_delete_account", {"ok": true})
	expect(online._client.forgotten, "the device forgets the account")
	expect_eq([_lists, online.profile.unseen_games, online._seen_unsent], [[[]], 0, []], "empty list, no badge, no marks")
	expect(not FileAccess.get_file_as_string(SEEN_PATH).contains("g1"), "nothing kept on the device either")
	expect_eq(_failed, 1, "the search of the old account is over")
	online._client.answer("bc_profile", _profile("u1", 5))
	online._client.answer("bc_games", _games(["g1", "g2"]))
	online._client.answer("bc_game_seen", {"unseen": 4})
	online._client.answer("bc_find_table", {"error": "late"})
	expect_eq([_lists.size(), online.profile.unseen_games, _failed], [1, 0, 1], "late answers change nothing")
	_sign_in(online, "u2", 1)
	expect_eq([online.profile.user_id, online.profile.unseen_games], ["u2", 1], "the new account starts clean")
	expect_eq(online._client.waiting("bc_game_seen").size(), 0, "and tells nothing of the old one")
	online.free()
	_forget_file()


func test_another_account_drops_the_old_list_and_keeps_its_marks() -> void:
	_forget_file()
	var online := _online()
	_sign_in(online, "u1", 1)
	online._on_game_seen("g1")
	online._on_load_games()
	_sign_in(online, "u2", 3)
	expect_eq([_lists, online.profile.unseen_games], [[[]], 3], "the list is emptied, the badge is the new one's")
	online._client.answer("bc_games", _games(["g1"]))
	expect_eq(_lists.size(), 1, "the old list comes too late")
	_sign_in(online, "u1", 1)
	expect_eq(online._seen_unsent, ["g1"], "back again: the unsent mark is still there")
	online.free()
	_forget_file()


func test_marks_go_one_by_one() -> void:
	_forget_file()
	var online := _online()
	_sign_in(online, "u1", 3)
	online._on_load_games()
	online._client.answer("bc_games", _games(["g1", "g2", "g3"]))
	online._on_game_seen("g1")
	online._on_game_seen("g2")
	online._on_game_seen("g2")
	expect_eq(online.profile.unseen_games, 1, "the badge falls at once")
	expect_eq(online._client.waiting("bc_game_seen").size(), 1, "one mark on its way")
	online._client.answer("bc_game_seen", {"unseen": 2})
	expect_eq(online.profile.unseen_games, 1, "the answer about the first does not bring the second back")
	expect_eq(online._client.waiting("bc_game_seen")[0].payload, {"id": "g2"}, "then the next one")
	online._client.answer("bc_game_seen", {"unseen": 1})
	expect_eq([online.profile.unseen_games, online._client.pending()], [1, 0], "all told, once each")
	online.free()
	_forget_file()


func test_old_profile_does_not_bring_the_badge_back() -> void:
	_forget_file()
	var online := _online()
	_sign_in(online, "u1", 1)
	online._on_load_games()
	online._client.answer("bc_games", _games(["g1"]))
	online._refresh_profile()
	online._on_game_seen("g1")
	online._client.answer("bc_profile", _profile("u1", 1).merged({"balance": 1500}))
	expect_eq([online.profile.unseen_games, online.profile.balance], [0, 1500], "the count is out of date, the rest is not")
	online._client.answer("bc_game_seen", {"unseen": 0})
	expect_eq(online._client.waiting("bc_profile").size(), 1, "the dropped count is asked for again")
	online._client.answer("bc_profile", _profile("u1", 1))
	expect_eq([online.profile.unseen_games, online._client.pending()], [1, 0], "a game that ended meanwhile is counted")
	online._refresh_profile()
	online._refresh_profile()
	online._client.answer("bc_profile", _profile("u1", 0), 1)
	online._client.answer("bc_profile", _profile("u1", 7))
	expect_eq(online.profile.unseen_games, 0, "of two profiles the later request wins")
	online.free()
	_forget_file()


func test_unsent_marks_survive_a_restart() -> void:
	_forget_file()
	var online := _online()
	_sign_in(online, "u1", 2)
	online._on_game_seen("g1")
	online._client.answer("bc_game_seen", {"error": "offline"})
	expect_eq(online._seen_unsent, ["g1"], "a lost mark waits")
	online.free()
	online = _online()
	_sign_in(online, "u1", 2)
	expect_eq(online.profile.unseen_games, 1, "after a restart the badge knows it was opened")
	expect_eq(online._client.waiting("bc_game_seen")[0].payload, {"id": "g1"}, "and the mark goes again")
	online._on_load_games()
	online._client.answer("bc_games", _games(["g1", "g2"]))
	expect_eq(_unseen_of(_lists.back()), ["g2"], "the list agrees with the badge")
	online._client.answer("bc_game_seen", {"unseen": 1})
	expect_eq(online.profile.unseen_games, 1, "the server agrees too")
	online.free()
	online = _online()
	_sign_in(online, "u1", 1)
	expect_eq(online._client.pending(), 0, "a told mark is forgotten")
	online.free()
	_forget_file()


func test_lost_reply_already_confirmed_by_list() -> void:
	_forget_file()
	var online := _online()
	_sign_in(online, "u1", 2)
	online._on_game_seen("g1")
	online._client.answer("bc_game_seen", {"error": "offline"})
	online.free()
	online = _online()
	_sign_in(online, "u1", 1)
	online._on_load_games()
	var reply := _games(["g1", "g2"])
	reply.games[0].seen = true
	online._client.answer("bc_games", reply)
	expect_eq(online.profile.unseen_games, 1, "a lost acknowledgement does not hide another game")
	expect_eq(online._seen_unsent, [], "the list confirms the pending mark")
	online._client.answer("bc_game_seen", {"unseen": 0})
	expect_eq(online.profile.unseen_games, 1, "a late duplicate reply cannot replace that list")
	online.free()
	_forget_file()


func test_old_list_does_not_replace_the_new_one() -> void:
	_forget_file()
	var online := _online()
	_sign_in(online, "u1", 1)
	online._on_load_games()
	online._on_load_games()
	online._client.answer("bc_games", _games(["g1", "g2"]), 1)
	online._client.answer("bc_games", _games(["g1"]))
	expect_eq(_lists.size(), 1, "the older answer is dropped")
	expect_eq([_unseen_of(_lists[0]), online.profile.unseen_games], [["g1", "g2"], 2], "the badge counts the list on screen")
	online._on_load_games()
	online._on_game_seen("g1")
	online._client.answer("bc_game_seen", {"unseen": 1})
	online._client.answer("bc_games", _games(["g1", "g2"]))
	expect_eq(_unseen_of(_lists.back()), ["g2"], "a list from before the mark keeps the game opened")
	expect_eq(online.profile.unseen_games, 1, "and the badge")
	online.free()
	_forget_file()


func test_one_search_at_a_time() -> void:
	_forget_file()
	var online := _online()
	online._on_find_table("quick", 4, 0)
	online._on_find_table("quick", 4, 0)
	expect_eq(online._client.waiting("bc_find_table").size(), 1, "a second press asks for nothing")
	online._client.answer("bc_find_table", {"error": "offline"})
	expect_eq(_failed, 1, "the screen hears of the failure")
	online._on_find_table("quick", 4, 0)
	expect_eq(online._client.waiting("bc_find_table").size(), 1, "and may try again")
	online._client.answer("bc_find_table", {"match_id": "m1"})
	expect_eq(_failed, 1, "a found table is no failure")
	online.online_link.up = false
	online._on_find_table("quick", 4, 0)
	expect_eq([_failed, online._client.pending()], [2, 0], "offline fails at once")
	online.free()


func test_again_button_waits_for_the_search() -> void:
	var scene: Node = load("res://src/game/scenes/result/result.tscn").instantiate()
	scene.online_events = OnlineEvents.new()
	var searches: Array = []
	scene.online_events.ev_find_table.connect(func(mode: String, size: int, fee: int) -> void: searches.append([mode, size, fee]))
	tree.root.add_child(scene)
	scene.initialize({"record": {"id": "g1", "kind": "public", "mode": "quick", "size": 4, "fee": 0, "state": "done", "seen": true, "players": []}})
	scene.again_button.pressed.emit()
	expect(scene.again_button.disabled, "locked while the search runs")
	scene.again_button.pressed.emit()
	expect_eq(searches.size(), 1, "duplicate presses cannot start another search")
	scene.online_events.ev_find_failed.emit()
	expect(not scene.again_button.disabled, "free again after a failure")
	scene.again_button.pressed.emit()
	expect_eq(searches, [["quick", 4, 0], ["quick", 4, 0]], "one search per press")
	scene.deinit()
	scene.queue_free()
	await tree.process_frame


func test_name_question_waits_for_the_result_to_close() -> void:
	var scene: Node = load("res://src/game/scenes/lobby/lobby.tscn").instantiate()
	scene.online_events = OnlineEvents.new()
	scene.profile = PlayerProfile.new()
	tree.root.add_child(scene)
	scene.initialize({})
	scene.on_event("ev.open_record", {})
	scene.profile.apply({"user_id": "u1", "name": "Хитрый Лис", "named": false, "visited": true})
	await tree.process_frame
	expect(not scene.name_dialog.visible and not scene.name_edit.has_focus(), "no question under an open result")
	scene.on_event("ev.close_record", {"window": ""})
	expect(scene.name_dialog.visible, "asked once the result is closed")
	scene.deinit()
	scene.queue_free()
	await tree.process_frame


func test_social_order_and_failed_refresh() -> void:
	var online := _online()
	var lists := []
	online.online_events.ev_social.connect(func(data: Dictionary) -> void: lists.append(data))
	online._on_load_social()
	online._on_load_social()
	online._client.answer("bc_social", {"friends": []}, 1)
	online._client.answer("bc_social", {"friends": [{"state": 2}]})
	online._on_load_social()
	online._client.answer("bc_social", {"error": "offline"})
	expect_eq(lists, [{"friends": []}], "late and failed refreshes never restore a stale badge")
	online._on_load_social()
	online._forget_session()
	online._client.answer("bc_social", {"friends": [{"state": 2}]})
	expect_eq(lists, [{"friends": []}, {}], "account change clears list and cancels outstanding reads")
	online.free()


func test_presence_two_devices_and_room_double_tap() -> void:
	var online := _online()
	var updates := []
	online.online_events.ev_friend_presence.connect(func(id: String, up: bool) -> void: updates.append([id, up]))
	online._followed["f"] = {"phone": true, "desktop": true}
	var event := NakamaRTAPI.StatusPresenceEvent.new()
	var device := NakamaRTAPI.UserPresence.new()
	device.user_id = "f"
	device.session_id = "desktop"
	event.leaves = [device]
	online._friend_presence(event, null)
	device.session_id = "phone"
	online._friend_presence(event, null)
	expect_eq(updates, [["f", true], ["f", false]], "only the last device going offline clears the dot")
	online._on_create_room(["f"])
	online._on_create_room(["f"])
	expect_eq(online._client.waiting("bc_create_room").size(), 1, "one room for a double tap")
	online._client.answer("bc_create_room", {"error": "offline"})
	expect(not online._creating_room, "can retry")
	for guests in [["a","b","c"], ["a","b","c","d"], ["a","b","c","d","e"]]:
		online._on_create_room(guests)
		expect_eq(online._client.waiting("bc_create_room")[0].payload.size, 4 if guests.size() == 3 else 6, "include host in table size")
		online._client.answer("bc_create_room", {"error": "offline"})
	online._on_open_company("legacy", ["a","b","c","d","e","f"])
	expect(online._client.waiting("bc_open_company").is_empty(), "avoid oversized invitation")
	online.free()


func test_company_open_once_and_fail_without_invites() -> void:
	var online := _online()
	online._on_open_company("team", ["f"])
	online._on_open_company("team", ["f"])
	expect_eq(online._client.waiting("bc_open_company").size(), 1, "double tap opens once")
	online._client.answer("bc_open_company", {"error": "offline"})
	expect_eq(online._client.waiting("bc_invite").size(), 0, "no invite if room failed")
	online._on_open_company("team", ["f"])
	online._forget_session()
	online._client.answer("bc_open_company", {"code": "CODE", "match_id": "m"})
	expect_eq(online._client.waiting("bc_invite").size(), 0, "old account must not invite")
	online.free()
