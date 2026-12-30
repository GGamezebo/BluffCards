extends "res://tests/e2e/awards_smoke.gd"

## Live «Реванш» against a LOCAL server (never the host): every copy plays one public quick game, then follows
## its role on the result with real presses. Copies of one group start together and meet at one table.
##   --role=yes      double-taps «Реванш» at once, must land at a new table with another player
##   --contacts      with --finish: two fresh profiles send from Result and accept from Record
##   --finish        local QA only, with yes: finish both games and verify both wallet deltas
##   --role=late     answers the call of another one, 5 s later
##   --role=drop     votes, loses the connection, checks that the vote is gone, votes again
##   --role=dropstart as «yes», and loses the connection as soon as the start is fixed: comes back to the new game
##   --role=cancel   votes, cancels, then «На главную»
##   --role=read     answers nothing and must keep the result
##   --role=alone    plays with bots only: no offer
## --six = six seats. Prints [rematch] lines with the ids of games; compare them between the copies.

var _contacts := false
var _sender := false
var _finish := false
var _role := "yes"
var _view_data: TableView = load("res://src/common/table_view.tres")
var _profile: PlayerProfile = load("res://src/common/player_profile.tres")
var _wrong: PackedStringArray = []
var _result: Node


func _run() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--role="):
			_role = arg.trim_prefix("--role=")
	_finish = "--finish" in OS.get_cmdline_user_args()
	_contacts = "--contacts" in OS.get_cmdline_user_args()
	if _contacts and not _finish:
		quit(1)
		return
	if _finish:
		var config := OnlineConfig.new()
		config.load_overrides()
		if config.address() != "127.0.0.1:7360" or config.use_ssl or not config.profile.begins_with("qa") or _role != "yes":
			quit(1)
			return
	_started_ms = Time.get_ticks_msec()
	DisplayServer.window_set_size(Vector2i(390, 844))
	_main = (load("res://main.tscn") as PackedScene).instantiate()
	root.add_child(_main)
	current_scene = _main
	var lobby := await _wait_scene("Lobby")
	await _wait(func() -> bool: return _profile.signed_in, "sign in")
	await _frames(30)
	if lobby.name_dialog.visible:
		lobby.name_dialog.close_button.pressed.emit()
	var before := _profile.balance
	for card in (lobby.home_window as HomeWindow).quick_cards:
		if card.seats == (6 if _six else 4):
			card.play_button.pressed.emit()
			break
	var table := await _wait_scene("Table", 60.0)
	await _wait(func() -> bool: return _view_data.phase() == "playing" and not table.get("_busy"), "the deal")
	await _hurry()
	_result = await _wait_scene("Result", 60.0)
	await create_timer(1.5).timeout
	var first := str(_view_data.data.get("game"))
	var result := JSON.stringify(_view_data.result().get("placements"))
	var coins := int(_view_data.result().get("coins", 0))
	var expected := before + coins + _contract_coins()
	await _wait(func() -> bool: return _profile.balance >= expected, "the wallet after the first game")
	var settled := _profile.balance
	if _finish:
		_check(settled == expected, "first payout including contracts")
	print("[rematch] first game=", first, " seat=", _view_data.me(), " rematch=", _view_data.rematch())
	_shot("result")
	if _contacts:
		_sender = _view_data.me() == 0
		if _sender:
			var card := _opponent(_result)
			await _wait(func() -> bool: return card.relation == ClubCard.NONE, "new opponent")
			await create_timer(0.45).timeout
			_shot("live_card")
			card.friend_button.pressed.emit()
			await _wait(func() -> bool: return card.relation == ClubCard.SENT, "sent")
			card.close()
		else:
			await create_timer(4.0).timeout
	var bar: RematchBar = _result.rematch
	match _role:
		"alone":
			_check(not bar.visible and _result.again_button.text == "Ещё раз", "no offer with bots only")
		"read":
			await _wait(func() -> bool: return str(_view_data.rematch().get("state")) == "closed", "the end of the gathering", 25.0)
			await create_timer(4.0).timeout
			_check(_result.is_inside_tree() and str(_view_data.data.get("game")) == first, "the reader stays")
			_check(JSON.stringify(_view_data.result().get("placements")) == result, "with the same result")
			_shot("reader")
		"cancel":
			bar.call_button.pressed.emit()
			await _wait(func() -> bool: return bar.mode == RematchBar.Mode.WAIT, "the own vote")
			_shot("wait")
			bar.cancel_button.pressed.emit()
			await _wait(func() -> bool: return bar.mode != RematchBar.Mode.WAIT, "the cancel")
			await create_timer(0.5).timeout
			_shot("cancelled")
		_:
			await _agree(bar)
			await _second_game(first)
	if not _finish:
		_check(_profile.balance == settled, "nothing is paid twice: %d, now %d" % [settled, _profile.balance])
	print("[rematch] user=", _profile.user_id, " wallet ", before, " → ", settled, " (prize ", coins, ") → ", _profile.balance)
	for problem in _wrong:
		print("[rematch] BAD ", problem)
	_main.queue_free()
	await create_timer(1.0).timeout
	print("[e2e] OK" if _wrong.is_empty() else "[e2e] FAIL")
	quit(0 if _wrong.is_empty() else 1)


func _contract_coins() -> int:
	var total := 0
	for step: Dictionary in _view_data.result().get("contracts", {}).get("steps", []):
		if step.before < step.need and step.after >= step.need:
			total += int(step.coins)
	return total


func _check(good: bool, what: String) -> void:
	if not good:
		_wrong.append(what)


func _agree(bar: RematchBar) -> void:
	if _role == "late":
		await _wait(func() -> bool: return bar.mode == RematchBar.Mode.CALL, "a call", 20.0)
		_shot("call")
		await create_timer(5.0).timeout
	_check(bar.visible, "the offer")
	bar.call_button.pressed.emit()
	bar.call_button.pressed.emit()
	if _contacts and _sender:
		_opponent(_result)
	if _role == "drop":
		await _wait(func() -> bool: return bar.mode == RematchBar.Mode.WAIT, "the own vote")
		(load("res://src/features/online/online_link.tres") as OnlineLink).socket.close()
		await _wait(func() -> bool: return not bar.visible, "the offer to go with the connection")
		await _wait(func() -> bool: return bar.visible, "the way back")
		print("[rematch] back: ", _view_data.rematch())
		_check(not bool(_view_data.rematch().get("voted", false)), "the vote did not come back")
		_shot("back")
		bar.call_button.pressed.emit()
	if _role == "dropstart":
		var link: OnlineLink = load("res://src/features/online/online_link.tres")
		_result.match_events.ev_rematch.connect(func() -> void:
			if str(_view_data.rematch().get("state")) == "started" and link.socket != null and _dropped_at < 0:
				_dropped_at = 1
				print("[rematch] cut at the start")
				link.socket.close.call_deferred())
	await create_timer(0.7).timeout
	if is_instance_valid(_result) and _result.is_inside_tree():
		_shot("voted")


func _second_game(first: String) -> void:
	await _wait_scene("Table", 40.0)
	await _wait(func() -> bool: return _view_data.phase() == "playing" and str(_view_data.data.get("game")) != first, "a new game")
	await create_timer(3.0).timeout
	_shot("second")
	print("[rematch] second game=", _view_data.data.get("game"), " size=", _view_data.size(), " names=", _view_data.seats().map(func(s: Dictionary) -> String: return str(s["name"])))
	_check(_view_data.size() == (6 if _six else 4), "the same size")
	if _finish:
		var before := _profile.balance
		await _hurry()
		_result = await _wait_scene("Result", 60.0)
		var coins := int(_view_data.result().get("coins", 0))
		var expected := before + coins + _contract_coins()
		await _wait(func() -> bool: return _profile.balance >= expected, "second payout")
		await create_timer(2.0).timeout
		_check(_profile.balance == expected, "second payout including contracts")
		print("[rematch] second prize=", coins, " wallet=", _profile.balance)
		_shot("second_result")
		_result.home_button.pressed.emit()
	else:
		# Give the others time to sit down, then leave: what is checked is the start.
		await create_timer(12.0).timeout
		_view_data.changed.emit()
		(load("res://src/game/scenes/match_session/match_events.tres") as MatchEvents).ev_leave.emit("")
	var lobby := await _wait_scene("Lobby")
	var games: GamesWindow = lobby.games_window
	lobby.window_stack.open_stacked_window(games)
	await _wait(func() -> bool: return games._tiles.size() >= 2, "two records")
	await _frames(20)
	_shot("games")
	if _finish:
		_check(games._tiles.size() == 2, "exactly two records for a fresh QA profile")
	print("[rematch] records=", games._tiles.size())
	if _contacts:
		games._on_pressed(1)
		var record := await _wait_scene("Record")
		await _frames(20)
		var card := _opponent(record)
		if not _sender:
			await _wait(func() -> bool: return card.relation == ClubCard.INCOMING, "incoming in history")
			await create_timer(0.45).timeout
			_shot("history_card")
			card.friend_button.pressed.emit()
		else:
			for i in 12:
				await create_timer(1.0).timeout
				if card.relation == ClubCard.FRIEND:
					break
				card.close()
				_opponent(record)
		await _wait(func() -> bool: return card.relation == ClubCard.FRIEND, "friends in history")
		await create_timer(0.45).timeout
		_shot("friends")
		print("[contacts] friends confirmed")


func _opponent(result: Node) -> ClubCard:
	for row in result.places_box.get_children():
		if row.get_meta("seat", -1) == (1 if _sender else 0):
			var button := row.get_node("Body/Cells/Avatar/OpenCard") as Button
			_check(button.is_visible_in_tree(), "opponent avatar")
			button.pressed.emit()
			break
	return result.club_card


## Moves go straight to the server and the pictures run faster: only the way to the result matters here.
func _hurry() -> void:
	var events: MatchEvents = load("res://src/game/scenes/match_session/match_events.tres")
	Engine.time_scale = 6.0
	var done := ""
	var sent_ms := 0
	while _view_data.phase() != "finished":
		_guard()
		await process_frame
		var deal := _view_data.deal()
		var now := str(deal)
		if not _view_data.is_my_turn() or (now == done and Time.get_ticks_msec() - sent_ms < 2000) or _view_data.hand().is_empty() and _view_data.deal_phase() == "open":
			continue
		done = now
		sent_ms = Time.get_ticks_msec()
		var hand := _view_data.hand()
		if _view_data.deal_phase() == "reply" and (hand.is_empty() or bool(deal.get("mandatory", false)) or randf() < 0.3):
			events.ev_intent.emit(MatchOps.CHECK, {"index": 0})
			continue
		var cards := hand.slice(0, 4)
		var payload := {"cards": cards}
		if _view_data.deal_phase() == "open":
			payload["rank"] = Cards.rank_of(cards[0])
		events.ev_intent.emit(MatchOps.PLAY, payload)
	Engine.time_scale = 1.0
