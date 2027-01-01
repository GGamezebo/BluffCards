extends TestCase

## «Контракты дня» on the client: guards of the shared data, late and lost answers of the server, the one
## button of the window, the way in and out through the HFSM, the strip of the result.

const Sync = preload("res://tests/cases/test_history_sync.gd")
const MARKS := "user://test_contracts.cfg"
const DAY := "2026-12-27"

var _contracts: DailyContracts = load("res://src/common/contracts/daily_contracts.tres")
var _events: OnlineEvents = load("res://src/game/scenes/online/online_events.tres")
var _profile: PlayerProfile = load("res://src/common/player_profile.tres")


func _answer(have: Array, chest: String, rev: int = 1, day: String = DAY, extra: Dictionary = {}) -> Dictionary:
	var out := {"day": day, "rev": float(rev), "now": 1000.0, "ends": 61000.0, "chest": {"coins": 10.0, "state": chest}, "goals": [
		{"id": "bluff5", "kind": "bluff", "need": 5.0, "min": 0.0, "coins": 15.0, "have": float(have[0])},
		{"id": "catch3", "kind": "catch", "need": 3.0, "min": 0.0, "coins": 20.0, "have": float(have[1])},
		{"id": "win1", "kind": "win", "need": 1.0, "min": 0.0, "coins": 30.0, "have": float(have[2])}]}
	out.merge(extra)
	return out


func _wait(frames: int = 4) -> void:
	for i in frames:
		await tree.process_frame


func _forget_marks() -> void:
	if FileAccess.file_exists(MARKS):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(MARKS))


func test_older_answers_never_win() -> void:
	var c := DailyContracts.new()
	expect(c.apply(_answer([5, 2, 0], "closed", 3)), "the first answer")
	expect_eq([c.done(), c.chest, c.goals[1]["have"]], [[true, false, false], "closed", 2], "read as whole numbers")
	expect(c.seconds_left() in [59, 60], "the clock runs from the server's time")
	expect(not c.apply(_answer([0, 0, 0], "closed", 2)), "an older revision is dropped")
	expect(c.apply(_answer([0, 0, 0], "closed", 1, "2026-12-28")), "a new day starts over")
	expect(not c.apply(_answer([5, 3, 1], "ready", 9)), "yesterday does not come back")
	expect_eq(c.day, "2026-12-28", "the new day stays")
	expect_eq(DailyContracts.clock(31336), "08:42:16", "clock")


func test_every_kind_has_its_look() -> void:
	var looks := load("res://src/common/contracts/contract_set.tres") as ContractSet
	for kind: String in ["bluff", "catch", "pile", "top", "win", "clean", "streak", "mask"]:
		var look := looks.of(kind)
		expect(look != looks.unknown and look.icon != null, "a look for " + kind)
		expect(not look.hint_of({"need": 1, "min": 5}).contains("{"), "numbers in the words of " + kind)
	expect(looks.of("later").icon != null, "a kind of a newer server still has a sign")


# ------------------------------------------------------------- the server's answers

func _online() -> Node:
	var online: Node = load("res://src/game/scenes/online/online.gd").new()
	online.online_events = OnlineEvents.new()
	online.online_link = Sync.FakeLink.new()
	online.profile = PlayerProfile.new()
	online.contracts = DailyContracts.new()
	online.notices = Notices.new()
	online.seen_path = "user://test_contracts_seen.cfg"
	online._log = LogChannel.new("online", load("res://src/common/log_settings.tres"))
	online._client = Sync.FakeClient.new()
	return online


func test_a_claim_is_sent_once_and_brings_its_chips() -> void:
	var online := _online()
	var claimed: Array = []
	online.online_events.ev_contracts_claimed.connect(func(coins: int) -> void: claimed.append(coins))
	online._load_contracts()
	online._client.answer("bc_contracts", _answer([5, 3, 1], "ready", 4, DAY, {"balance": 1000}))
	online._refresh_profile() # asked before the payment, answered after it
	online._on_claim_contracts(DAY)
	online._on_claim_contracts(DAY)
	expect_eq(online._client.waiting("bc_contracts_claim").size(), 1, "one request for two presses")
	online._client.answer("bc_contracts_claim", _answer([5, 3, 1], "claimed", 5, DAY, {"balance": 1010, "coins": 10}))
	expect_eq([claimed, online.profile.balance, online.contracts.chest], [[10], 1010, "claimed"], "paid and open")
	online._client.answer("bc_profile", {"user_id": "a", "balance": 1000})
	expect_eq(online.profile.balance, 1010, "an old profile does not take the chips back")
	online.free()


func test_delayed_claim_and_duplicate_notice() -> void:
	var online := _online()
	var notices: Array = []
	online.notices.ev_pushed.connect(func() -> void: notices.append(online.notices.take()))
	online._on_claim_contracts(DAY)
	online._load_contracts()
	var current := _answer([5, 3, 1], "claimed", 5, DAY, {"balance": 1050, "late": 10})
	online._client.answer("bc_contracts", current)
	online._client.answer("bc_contracts_claim", _answer([5, 3, 1], "claimed", 5, DAY, {"balance": 1010, "coins": 10}))
	expect_eq(online.profile.balance, 1050, "a delayed claim cannot rewind the wallet")
	online._client.answer("bc_contracts", current)
	expect_eq(notices.size(), 1, "the same automatic payment is announced once")
	current["now"] = 2000
	online._load_contracts()
	online._client.answer("bc_contracts", current)
	expect_eq(notices.size(), 2, "a different automatic payment can arrive the same day")
	online.free()


func test_a_lost_answer_is_read_again() -> void:
	var online := _online()
	var heard: Array = []
	online.online_events.ev_contracts_claimed.connect(func(coins: int) -> void: heard.append(coins))
	online.online_events.ev_contracts_failed.connect(func() -> void: heard.append("failed"))
	online.contracts.apply(_answer([5, 3, 1], "ready", 4))
	online._on_claim_contracts(DAY)
	online._client.answer("bc_contracts_claim", {"error": "offline"})
	expect_eq(heard, [], "nothing is known yet")
	online._client.answer("bc_contracts", _answer([5, 3, 1], "claimed", 5, DAY, {"balance": 1010}))
	expect_eq([heard, online.profile.balance], [[0], 1010], "it had been paid: open, no number of our own")
	online.contracts.reset()
	online.contracts.apply(_answer([5, 3, 1], "ready", 4))
	heard.clear()
	online._on_claim_contracts(DAY)
	online._client.answer("bc_contracts_claim", {"error": "busy"})
	online._client.answer("bc_contracts", _answer([5, 3, 1], "ready", 4))
	expect_eq([heard, online.contracts.chest], [["failed"], "ready"], "not paid: may be pressed again")
	online._on_claim_contracts(DAY)
	expect_eq(online._client.waiting("bc_contracts_claim").size(), 1, "and it is asked again")
	online.free()


func test_no_contracts_on_the_server() -> void:
	var online := _online()
	online._load_contracts()
	online._client.answer("bc_contracts", {"error": "off"})
	expect_eq(online.contracts.state, DailyContracts.State.OFF, "switched off")
	online._load_contracts()
	online._client.answer("bc_contracts", _answer([0, 0, 0], "closed"))
	online._load_contracts()
	online._client.answer("bc_contracts", {"error": "offline"})
	expect(online.contracts.is_ready(), "a failed answer keeps what is known")
	online.free()


# ------------------------------------------------------------- the window

func _window(from: String) -> Node:
	var scene: Node = load("res://src/game/scenes/contracts/contracts.tscn").instantiate()
	scene.marks_path = MARKS
	tree.root.add_child(scene)
	scene.initialize({"from": from})
	await _wait()
	return scene


func _drop(scene: Node) -> void:
	scene.deinit()
	scene.queue_free()
	await _wait(2)


func test_the_button_follows_the_state() -> void:
	_forget_marks()
	var asked: Array = []
	var on_claim := func(day: String) -> void: asked.append(day)
	_events.ev_claim_contracts.connect(on_claim)
	for from: String in ["lobby", "result"]:
		var idle: String = "Играть" if from == "lobby" else "Ещё раз"
		_contracts.reset()
		var scene := await _window(from)
		expect(scene.message.visible and not scene.board.visible, "waiting for the server")
		expect_eq([scene.main_button.text, scene.main_button.disabled], [idle, false], "one can play all the same")
		_contracts.apply(_answer([5, 3, 1], "ready", 1))
		expect_eq(scene.main_button.text, "Открыть сундук", "three of three")
		asked.clear()
		scene.main_button.pressed.emit()
		scene.main_button.pressed.emit()
		scene.chest.pressed.emit()
		expect_eq([asked, scene.main_button.disabled], [[DAY], true], "one claim for any number of taps")
		_events.ev_contracts_failed.emit()
		expect_eq([scene.main_button.text, scene.main_button.disabled], ["Открыть сундук", false], "failed: open to a new try")
		scene.chest.pressed.emit()
		expect_eq(asked.size(), 2, "the chest is the same action")
		_contracts.apply(_answer([5, 3, 1], "claimed", 2))
		_events.ev_contracts_claimed.emit(10)
		expect_eq([scene.main_button.text, scene.main_button.disabled], [idle, true], "no tap goes through into a search")
		scene.main_button.pressed.emit()
		await tree.create_timer(2.0).timeout
		expect_eq([scene.main_button.disabled, scene.chest.state, scene.chest.stamp.visible], [scene._closing, "claimed", true], "then it plays")
		await _drop(scene)
	_events.ev_claim_contracts.disconnect(on_claim)
	_contracts.reset()


func test_hints_do_not_move_the_window() -> void:
	_contracts.reset()
	_contracts.apply(_answer([5, 2, 0], "closed"))
	var scene := await _window("lobby")
	await tree.create_timer(0.5).timeout
	var before: Array = scene.tickets.map(func(t: Control) -> Rect2: return t.get_global_rect())
	await finger(scene.tickets[1], 0.0)
	expect(scene.hint.visible and scene.hint.text.contains("3"), "a tap tells the condition")
	expect_eq(scene.tickets.map(func(t: Control) -> Rect2: return t.get_global_rect()), before, "nothing moves")
	await finger(scene.tickets[1], 0.0)
	expect(not scene.hint.visible, "the second tap closes it")
	await finger(scene.chest, 0.0)
	expect(scene.hint.visible and scene.hint.text.contains("+10"), "a shut chest tells its condition and prize")
	expect_eq(swipe_blockers(scene.get_node("Column/Frame/Paper/Scroll")), [] as Array[String], "a finger scrolls over everything")
	await _drop(scene)
	_contracts.reset()


func test_the_seal_breaks_once_a_day() -> void:
	_forget_marks()
	var marks := ContractMarks.new(MARKS)
	expect(marks.first_time(ContractMarks.OPENED, "a", DAY), "the first look of the day")
	expect(not marks.first_time(ContractMarks.OPENED, "a", DAY), "then it lies broken")
	expect(marks.first_time(ContractMarks.OPENED, "b", DAY), "another account has its own seal")
	expect(marks.first_time(ContractMarks.OPENED, "a", "2026-12-28"), "a new day, a new letter")
	_forget_marks()


# ------------------------------------------------------------- the way in and out

func _boot(first: String) -> HFSM:
	var app: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://src/game/hfsm/app_hfsm.json"))["App"]
	var states := {}
	for name: String in ["Lobby", "Result"]:
		states[name] = app["states"][name]
		states[name]["scene"] = {"id": name.to_lower(), "async_loading": false}
	var host := Control.new()
	host.set_anchors_preset(Control.PRESET_FULL_RECT)
	tree.root.add_child(host)
	var paths := {}
	for id: String in ["lobby", "result", "contracts"]:
		paths[id] = "res://src/game/scenes/%s/%s.tscn" % [id, id]
	var hfsm := HFSM.new(HfsmLoader.load_tree({"App": {"states": states}}), {}, {"host": host, "paths": paths})
	hfsm.set_meta("host", host)
	hfsm.add_event(first)
	await _wait(8)
	return hfsm


func _shut(hfsm: HFSM) -> void:
	var host: Node = hfsm.get_meta("host")
	hfsm.clear()
	host.queue_free()
	await _wait(2)


func _cancel() -> void:
	var event := InputEventAction.new()
	event.action = "ui_cancel"
	event.pressed = true
	tree.root.push_input(event)
	await _wait(8)


func _as_player(lesson_done: bool, games: int) -> Array:
	var kept := [_profile.signed_in, _profile.named, _profile.visited, _profile.lesson_done, _profile.completed_games]
	_set_player([true, true, true, lesson_done, games])
	return kept


func _set_player(values: Array) -> void:
	_profile.signed_in = values[0]
	_profile.named = values[1]
	_profile.visited = values[2]
	_profile.lesson_done = values[3]
	_profile.completed_games = values[4]


func test_the_row_comes_with_the_end_of_the_lesson() -> void:
	var kept := _as_player(false, 0)
	_contracts.reset()
	_contracts.apply(_answer([5, 2, 0], "closed"))
	var hfsm := await _boot("ev.open_menu")
	var home: HomeWindow = hfsm.get_mounted_scene("Lobby").home_window
	expect(not home.plaque.visible, "no contracts before the lesson")
	_profile.completed_games = 2
	_profile.emit_changed()
	expect(not home.plaque.visible and home.tagline.visible, "however many games were played")
	_profile.completed_games = 0
	_profile.lesson_done = true
	_profile.emit_changed()
	expect(home.plaque.visible and home.tagline.visible and not home.intro.visible, "the lesson is over: here they are, under the picture")
	await _wait()
	expect(not home.plaque.get_global_rect().intersects(home.hero.get_global_rect()), "Masha is not covered")
	_contracts.reset()
	expect(home.plaque.visible, "it keeps its place while the server is asked")
	home.gift.clear(true)
	_contracts.reset(DailyContracts.State.OFF)
	expect(not home.plaque.visible, "no contracts, no plaque")
	home.gift.clear()
	await _shut(hfsm)
	_set_player(kept)
	_contracts.reset()


func test_the_plaque_brings_news() -> void:
	var kept := _as_player(true, 2)
	var notices: Notices = load("res://src/common/notices/notices.tres")
	notices.clear()
	_contracts.reset()
	_contracts.apply(_answer([5, 2, 0], "closed"))
	notices.push("Партия идёт без вас", "games", 120.0) # said while leaving the table, before the menu
	notices.push("Партия идёт без вас", "games", 120.0)
	var hfsm := await _boot("ev.open_menu")
	var lobby: Node = hfsm.get_mounted_scene("Lobby")
	var row: ContractsRow = lobby.home_window.contracts_row
	expect(row.is_telling() and row.news_label.text == "Партия идёт без вас", "it waited for the menu")
	var height := row.size.y
	row.news_sec = 0.2
	notices.push("Награда за прошлые дни · +10", "contracts")
	row.pressed.emit()
	await _wait(4)
	expect(lobby.games_window.visible and hfsm.get_mounted_scene("Contracts") == null, "a tap leads to what it tells of")
	lobby.window_stack.open_stacked_window(lobby.home_window)
	await tree.create_timer(0.5).timeout
	expect(row.is_telling() and row.news_label.text.contains("+10"), "then the next one, once the menu is back")
	await tree.create_timer(1.2).timeout
	expect(not row.is_telling() and row.contracts_page.visible and is_zero_approx(row.contracts_page.position.y), "the contracts are back by themselves")
	expect_eq(row.size.y, height, "the plaque keeps its size")
	row.pressed.emit()
	await _wait(8)
	expect(hfsm.get_mounted_scene("Contracts") != null, "and a tap opens them again")
	await _shut(hfsm)
	notices.push("late", "games", 0.01)
	await tree.create_timer(0.05).timeout
	expect(notices.take().is_empty(), "old news are not told")
	_set_player(kept)
	_contracts.reset()


func test_news_without_the_plaque_are_toasts() -> void:
	var kept := _as_player(false, 2)
	var notices: Notices = load("res://src/common/notices/notices.tres")
	notices.clear()
	var toasts: Array = []
	var on_toast := func(text: String) -> void: toasts.append(text)
	_events.ev_toast.connect(on_toast)
	var hfsm := await _boot("ev.open_menu")
	notices.push("Партия идёт без вас", "games")
	expect_eq(toasts, ["Партия идёт без вас"], "before the lesson")
	await _shut(hfsm)
	_events.ev_toast.disconnect(on_toast)
	_set_player(kept)


func test_from_the_menu_and_back() -> void:
	var kept := _as_player(true, 2)
	_contracts.reset()
	_contracts.apply(_answer([5, 2, 0], "closed"))
	var searches: Array = []
	var on_find := func(mode: String, size: int, fee: int) -> void: searches.append([mode, size, fee])
	_events.ev_find_table.connect(on_find)
	var hfsm := await _boot("ev.open_menu")
	var lobby: Node = hfsm.get_mounted_scene("Lobby")
	lobby.home_window.contracts_row.pressed.emit()
	await _wait(8)
	expect(hfsm.get_mounted_scene("Contracts") != null and not lobby.content.visible, "the window over the menu")
	await _cancel()
	expect(hfsm.get_mounted_scene("Contracts") == null and lobby.content.visible, "«Назад» leads to the menu")
	lobby.home_window.contracts_row.pressed.emit()
	await _wait(8)
	hfsm.get_mounted_scene("Contracts").back_button.pressed.emit()
	await _wait(8)
	expect(hfsm.get_mounted_scene("Contracts") == null and lobby.content.visible, "so does the arrow in the corner")
	lobby.home_window.contracts_row.pressed.emit()
	await _wait(8)
	hfsm.get_mounted_scene("Contracts").main_button.pressed.emit()
	await _wait(8)
	expect(lobby.home_window.is_visible_in_tree() and searches.is_empty(), "«Играть» shows the tables, the choice is the player's")
	await _shut(hfsm)
	_events.ev_find_table.disconnect(on_find)
	_set_player(kept)
	_contracts.reset()


func test_from_the_result_and_back() -> void:
	var kept := _as_player(true, 2)
	var live: TableView = load("res://src/common/table_view.tres")
	var before := live.data
	live.data = (load("res://src/game/scenes/result/demo_view.tres") as TableView).data.duplicate(true)
	live.data["game"] = "contracts-way"
	live.data["result"].merge({"final": true, "contracts": _steps()}, true)
	_contracts.reset()
	_contracts.apply(_answer([5, 2, 0], "closed"))
	var searches: Array = []
	var on_find := func(mode: String, size: int, fee: int) -> void: searches.append([mode, size, fee])
	var leaves: Array = []
	var match_events: MatchEvents = load("res://src/game/scenes/match_session/match_events.tres")
	var on_leave := func(window: String) -> void: leaves.append(window)
	_events.ev_find_table.connect(on_find)
	match_events.ev_leave.connect(on_leave)
	_profile.lesson_done = false
	var early := await _boot("ev.open_result")
	expect(not early.get_mounted_scene("Result").contract_strip.visible, "no strip before the lesson")
	await _shut(early)
	_profile.lesson_done = true
	var hfsm := await _boot("ev.open_result")
	var result: Node = hfsm.get_mounted_scene("Result")
	expect(result.contract_strip.visible, "the strip")
	result.contract_strip.pressed.emit()
	await _wait(8)
	var window: Node = hfsm.get_mounted_scene("ResultContracts")
	expect(window != null and window.main_button.text == "Ещё раз", "the window over the result")
	await _cancel()
	expect(hfsm.get_mounted_scene("ResultContracts") == null and result.content.visible and leaves.is_empty(), "«Назад» never leaves the table")
	result.contract_strip.pressed.emit()
	await _wait(8)
	window = hfsm.get_mounted_scene("ResultContracts")
	window.main_button.pressed.emit()
	window.main_button.pressed.emit()
	await _wait(8)
	expect_eq(searches, [[live.data["mode"], int(live.data["size"]), 0]], "one search, the same table")
	expect(result.again_button.disabled, "and the result waits for it")
	await _shut(hfsm)
	_events.ev_find_table.disconnect(on_find)
	match_events.ev_leave.disconnect(on_leave)
	live.data = before
	_set_player(kept)
	_contracts.reset()


# ------------------------------------------------------------- the strip of the result

func _steps() -> Dictionary:
	return {"day": DAY, "steps": [
		{"id": "bluff5", "kind": "bluff", "need": 5.0, "min": 0.0, "coins": 15.0, "before": 2.0, "after": 5.0},
		{"id": "catch3", "kind": "catch", "need": 3.0, "min": 0.0, "coins": 20.0, "before": 1.0, "after": 2.0},
		{"id": "win1", "kind": "win", "need": 1.0, "min": 0.0, "coins": 30.0, "before": 0.0, "after": 0.0}]}


func _strip() -> ContractStrip:
	var strip: ContractStrip = load("res://src/game/scenes/result/contract_strip.tscn").instantiate()
	strip.set_meta("rung", [0])
	strip.ev_done.connect(func() -> void: strip.get_meta("rung")[0] += 1)
	tree.root.add_child(strip)
	return strip


func test_the_strip_plays_once_and_keeps_its_height() -> void:
	var strip := _strip()
	var yes := func() -> bool: return true
	strip.setup({"contracts_pending": true}, true, yes, 0.0)
	await _wait()
	expect(strip.visible, "a place for the late count")
	var height := strip.size.y
	strip.setup({"contracts": _steps()}, true, yes, 0.0)
	expect_eq(strip.cells[0].count.text, "2/5", "from what it was")
	strip.setup({"contracts": _steps()}, true, yes, 0.0) # a repeated view
	await tree.create_timer(1.3).timeout
	expect_eq([strip.cells[0].check.visible, strip.cells[1].count.text, strip.cells[2].count.text], [true, "2/3", "0/1"], "to what the game made")
	expect_eq(strip.get_meta("rung"), [1], "one goal done, told once")
	expect_eq(strip.size.y, height, "the height does not change")
	strip.queue_free()


func test_the_strip_of_a_record_is_still() -> void:
	var strip := _strip()
	strip.setup({"contracts": _steps()}, false, func() -> bool: return true, 0.0)
	expect(strip.visible and strip.disabled and not strip.chevron.visible, "a picture, not a button")
	expect(strip.cells[0].check.visible and strip._tween == null, "at once as it ended")
	strip.queue_free()
	var old := _strip()
	old.setup({}, false, func() -> bool: return true, 0.0)
	expect(not old.visible, "an old record has none")
	old.queue_free()
	var view := GameRecord.new({"id": "g", "players": [], "extra": {"contracts": _steps()}}).to_view()
	expect(view["result"].has("contracts"), "the record carries them to the screen")
	expect(not GameRecord.new({"id": "g", "players": [], "extra": {}}).to_view()["result"].has("contracts"), "nothing is made up")
