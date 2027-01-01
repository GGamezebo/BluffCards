extends TestCase

## «Лидеры» by the approved mock-up: three tables, everybody or friends, neighbours, goals,
## the player off the table; level and long numbers in the top bar. Data: tests/e2e/leaders_demo.gd.

const Demo := preload("res://tests/e2e/leaders_demo.gd")

var _requests: Array = []


func test_account_progress() -> void:
	var scene := await _open()
	var account: AccountWindow = scene.account_window
	var player := PlayerProfile.new()
	player.apply({"user_id":"a", "level_items":[
		{"level":10, "kind":"title", "id":"sharper"},
		{"level":15, "kind":"title", "id":"future"},
		{"level":2, "kind":"title", "id":"guest"}]})
	player.level = 90
	player.level_xp = 1075
	player.level_xp_need = 1075
	player.level_prestige_need = 50
	player.prestige = 20
	account.setup(player)
	expect_eq(account.title_label.text, "Шулер", "highest supported title")
	player.apply({"user_id":"a", "level_items":null})
	expect_eq(player.club_title(), "Шулер", "temporary read failure keeps the title")
	player.apply({"user_id":"b"})
	expect_eq(player.club_title(), "", "items never follow a different account")
	expect_eq(account.experience.share, 1.0, "experience stays full while waiting for prestige")
	expect_eq([account.prestige_need.visible, account.prestige_need.text], [true, "Престиж 20 / 50"], "lifetime prestige required")
	expect_eq([account.level_number.text, account.xp_label.text], ["90", "%s / %s XP" % [Cards.chips(1075), Cards.chips(1075)]], "level in the octagon, experience on the card of the path")
	player.level = 100
	player.level_xp_need = 0
	account.setup(player)
	expect(account.experience.share == 1.0 and account.xp_label.text == "Максимум" and not account.prestige_need.visible, "a full bar and no next level at max")
	await _close(scene)


func _open(viewport_size := Vector2i(720, 1558)) -> Node:
	var viewport := SubViewport.new()
	viewport.size = viewport_size
	tree.root.add_child(viewport)
	var scene: Node = load("res://src/game/scenes/lobby/lobby.tscn").instantiate()
	viewport.add_child(scene)
	scene.initialize(scene._default_data())
	_requests.clear()
	scene.online_events.ev_load_leaders.connect(_on_load)
	scene.window_stack.open_stacked_window(scene.leaders_window)
	await _layout()
	return scene


func _close(scene: Node) -> void:
	scene.online_events.ev_load_leaders.disconnect(_on_load)
	scene.deinit()
	scene.get_parent().queue_free()
	await tree.process_frame


func _on_load(board: String, scope: String) -> void:
	_requests.append([board, scope])


func _layout() -> void:
	for i in 4:
		await tree.process_frame


func _press(switch: Segmented, index: int) -> void:
	(switch.row.get_child(index) as Button).pressed.emit()


func _names(box: Node) -> Array:
	return box.get_children().map(func(r: LeaderRow) -> String: return "%s %s" % [r.rank_label.text, r.name_label.text])


func test_tabs_and_scope_ask_the_server() -> void:
	var scene := await _open()
	var window: LeadersWindow = scene.leaders_window
	expect_eq(_requests, [["season", "all"]], "opens on the season")
	expect(window.note_label.visible and not window.dock.visible, "loading note before the first answer")
	_press(window.tabs, 3)
	_press(window.scope_switch, 1)
	_press(window.tabs, 4)
	expect_eq(_requests.slice(1), [["hall", "all"], ["hall", "friends"], ["rich", "friends"]], "every switch asks for its table")
	await _close(scene)


func test_neighbours_goal_and_late_answers() -> void:
	var scene := await _open()
	var window: LeadersWindow = scene.leaders_window
	scene.online_events.ev_leaders.emit(Demo.answer("season", "all", "far"))
	var first := window.list.get_child(0)
	window.on_window_enter()
	scene.online_events.ev_leaders.emit(Demo.answer("season", "all", "far"))
	expect(is_same(first, window.list.get_child(0)), "reuse leaderboard rows on reopen and refresh")
	expect_eq(window.podiums[0].places.map(func(p: PodiumPlace) -> String: return p.name_label.text), ["Донна Роза", "Рыжий Лис", "Мадам Вуаль"], "podium")
	expect_eq(_names(window.list), ["4 Ира", "5 Макс", "6 Капитан", "7 Жемчужина", "8 Тихон", "9 Скарлетт", "10 Олег"], "the rest of the top")
	expect_eq(_names(window.near_list), ["246 Тихая Выдра", "247 Борис", "248 Вы", "249 Маша", "250 Вера"], "neighbours")
	expect_eq([window.dock_title.text, window.goal_label.text], ["◆ ВЫ И СОСЕДИ ◆", "До 247-го места: 4 престижа"], "goal")
	window.info.button_pressed = true
	expect(window.details.visible and window.details.text == window.boards[0].explanation, "ranking details")
	window.info.button_pressed = false
	expect(not window.details.visible, "dismiss ranking details")
	expect_eq([window.heading_label.text, window.season_left_label.text], ["Чемпионы", "Ещё 12 дней"], "season line")
	_press(window.tabs, 4)
	scene.online_events.ev_leaders.emit(Demo.answer("hall", "all", "far"))
	expect(window.note_label.visible and window.list.get_child_count() == 0, "an answer for another tab is not shown")
	scene.online_events.ev_leaders.emit(Demo.answer("rich", "all", "far"))
	expect_eq([window.goal_label.text, window.podiums[4].places[0].score_label.text], ["До 187-го места: 601 фишка", "4,8 млн"], "chips wording")
	expect(not window.season_left_label.visible, "chips have no season")
	_press(window.tabs, 3)
	expect_eq(window.goal_label.text, "До 312-го места: 7 престижа", "a kept answer shows at once")
	scene.online_events.ev_leaders.emit({"error": "timeout", "board": "hall", "scope": "all"})
	expect_eq(window.list.get_child_count(), 7, "a failed refresh keeps the table")
	await _close(scene)


func test_top_friends_and_off_the_table() -> void:
	var scene := await _open()
	var window: LeadersWindow = scene.leaders_window
	var events: OnlineEvents = scene.online_events
	events.ev_leaders.emit(Demo.answer("season", "all", "top"))
	expect_eq([window.dock_title.text, window.goal_label.text], ["◆ ВЫ НА 7-М МЕСТЕ ◆", "До 6-го места: 34 престижа"], "inside the top")
	expect(not window.near_panel.visible, "no neighbours inside the top")
	expect_eq(window.list.get_child(3).theme_type_variation, &"NoirLeaderRowMe", "the gold row is the player's")
	events.ev_leaders.emit(Demo.answer("season", "all", "none"))
	expect(window.join_box.visible and not window.goal_label.visible, "no prestige yet: the way to the tournaments")
	_press(window.tabs, 4)
	events.ev_leaders.emit(Demo.answer("rich", "all", "none"))
	expect(window.join_label.text.contains("фишки"), "the chips table explains its own way in")
	_press(window.tabs, 0)
	window.tournaments_button.pressed.emit()
	expect(scene.tournaments_window.visible, "«К турнирам» opens the tournaments")
	scene.window_stack.open_stacked_window(window)
	_press(window.scope_switch, 1)
	events.ev_leaders.emit(Demo.answer("season", "friends", "far"))
	expect_eq([window.dock_title.text, window.goal_label.text], ["◆ ВЫ СРЕДИ ДРУЗЕЙ ◆", "До 3-го места: 4 престижа"], "friends")
	var alone := {"rank": 1, "name": "Я", "avatar": 1, "score": 5, "me": true}
	events.ev_leaders.emit({"board": "season", "scope": "friends", "rows": [alone], "near": [], "me": alone, "goal": null, "season": {"number": 1, "ends_in_sec": 60}})
	expect_eq(window.goal_label.text, "Добавьте друзей, чтобы соревноваться", "no friends yet")
	expect_eq(window.podiums[0].places.map(func(p: PodiumPlace) -> bool: return p.visible), [true, false, false], "free places are empty")
	await _close(scene)


func test_everything_fits() -> void:
	for viewport_size: Vector2i in [Vector2i(720, 1280), Vector2i(720, 1558), Vector2i(2048, 1280)]:
		var scene := await _open(viewport_size)
		var window: LeadersWindow = scene.leaders_window
		scene.online_events.ev_leaders.emit(Demo.answer("season", "all", "far"))
		await _layout()
		var area := (scene.get_node("Column/Frame/Windows") as Control).get_global_rect().grow(0.5)
		for part: Control in [window.dock, window.scope_switch, window.tabs, window.goal_label]:
			expect(area.encloses(part.get_global_rect()), "%s stays on screen at %s" % [part.name, viewport_size])
		expect(window.near_list.get_children().any(func(r: LeaderRow) -> bool: return r.visible and r.name_label.text == "Вы"), "the player's row is shown at %s" % viewport_size)
		for amounts: Array in [[24500, 349], [999999, 12345], [48120000, 99999]]:
			scene.profile.apply({"balance": amounts[0], "prestige": amounts[1], "level": 100, "named": true})
			await _layout()
			var token: Rect2 = scene.app_bar.level_label.get_global_rect()
			expect(token.end.x <= viewport_size.x, "level token stays on screen at %s with %s" % [viewport_size, amounts])
			expect_eq(scene.app_bar.level_label.text, "100", "level of the profile")
		await _close(scene)


func test_time_left_and_counted() -> void:
	expect_eq([86400 * 12 + 5, 86400, 86399, 3600, 3599, 0].map(LeadersWindow.time_left_text),
		["Ещё 12 дней", "Ещё 1 день", "Ещё 23 часа", "Ещё 1 час", "Меньше часа", "Меньше часа"], "season countdown")
	var forms: PackedStringArray = ["фишка", "фишки", "фишек"]
	expect_eq([1, 3, 12, 186001].map(func(n: int) -> String: return Cards.counted(n, forms)), ["1 фишка", "3 фишки", "12 фишек", "186 001 фишка"], "noun forms")
	expect_eq([999999, 1000000, 4812000, 1200000000].map(Cards.chips_short), ["999 999", "1,0 млн", "4,8 млн", "1,2 млрд"], "short amounts")


func test_monthly_boards() -> void:
	var scene := await _open()
	var window: LeadersWindow = scene.leaders_window
	_press(window.tabs, 1)
	expect_eq(_requests.back(), ["streak","all"], "streak request")
	_press(window.tabs, 2)
	expect_eq(_requests.back(), ["mastery","all"], "mastery request")
	window.setup({"board":"mastery","scope":"all","qualification":{"games":18,"required":30}})
	expect_eq(window.join_label.text, "Публичные партии · 18/30", "qualifying games")
	expect(not window.tournaments_button.visible, "free public tables count too")
	var row := {"name":"Вы","rank":1,"me":true,"score":4839}
	window.setup({"board":"mastery","scope":"all","rows":[row],"me":row})
	expect_eq(window.podiums[2].places[0].score_label.text, "48,39%", "percent on podium")
	expect_eq(window.boards[2].score_text(10000), "100%", "perfect score")
	await _close(scene)


func test_season_envelope() -> void:
	var scene := await _open(Vector2i(720, 1280))
	var window: LeadersWindow = scene.leaders_window
	var dialog = scene.season_dialog
	var result := {"season":2, "rank":127, "top":20, "chips":800, "king":false, "need":34, "target":10}
	var data := Demo.answer("season","all","far")
	data.prize = {"season":2, "starts":2, "paid":10, "required":10, "standing":result, "tiers":[]}
	for pair in [[1,5000],[5,2500],[10,1500],[20,800],[35,400],[50,200]]:
		data.prize.tiers.append({"top":pair[0], "chips":pair[1]})
	data.prize.history = [{"season":2,"rank":127,"total":1000,"games":18,"points":70,"top":20,"king":false,"chips":800,"pending":false}]
	window.setup(data)
	expect(window.prize_button.visible, "forecast from server")
	window.prize_button.pressed.emit()
	await _layout()
	expect(dialog.visible and dialog.summary.text.contains("800") and dialog.hint.text.contains("34"), "next tier")
	expect(dialog.panel.size.y <= 1280 and dialog.panel.size.x <= 720,"fits phone")
	dialog.secondary_button.pressed.emit()
	expect(dialog.history.visible and dialog.history.get_node("List").get_child(0).text.contains("800"), "private season archive")
	dialog.secondary_button.pressed.emit()
	expect(dialog.tiers.visible and not dialog.history.visible, "return to forecast")
	dialog.close()
	var seen := []
	dialog.ev_seen.connect(func(id: String, number: int) -> void: seen.append([id,number]))
	dialog.present(result,"tester")
	dialog.primary_button.pressed.emit()
	expect(dialog.summary.text.contains("800"), "opened envelope")
	dialog.primary_button.pressed.emit()
	expect_eq(seen,[["tester",2]],"one confirmation")
	dialog.present({"season":3,"rank":77,"king":false,"top":0,"chips":0},"tester")
	expect(not dialog.hero.get_parent().visible and dialog.primary_button.text == "Понятно", "no coins outside top half")
	dialog.primary_button.pressed.emit()
	expect_eq(seen.back(),["tester",3],"acknowledge result without chips")
	dialog.forecast(data.prize)
	expect(dialog.hero.get_parent().visible, "forecast restores the envelope")
	dialog.close()
	var player := PlayerProfile.new()
	player.apply({"season_king":true,"title":"season_king"})
	expect_eq(player.club_title(),"Король сезона","temporary title")
	player.apply({"season_king":false,"title":""})
	expect(not player.owned_titles().has("season_king"),"expires")
	await _close(scene)


## The first table comes while the menu rests, the others once the player is in the window, one by one.
func test_tables_load_ahead() -> void:
	var scene := await _open()
	var window: LeadersWindow = scene.leaders_window
	scene.window_stack.open_stacked_window(scene.home_window)
	window.forget()
	_requests.clear()
	scene.profile.apply({"user_id": "ahead", "named": true, "visited": true, "lesson_done": true, "completed_games": 9})
	scene._on_profile_changed()
	expect(scene._is_quiet() and not scene._leaders_ahead.is_stopped() and _requests.is_empty(), "the menu comes up first")
	scene._leaders_ahead.timeout.emit()
	expect_eq(_requests, [["season", "all"]], "then the table the window opens with")
	scene.online_events.ev_leaders.emit(Demo.answer("season", "all", "far"))
	scene._leaders_ahead.timeout.emit()
	expect_eq(_requests.size(), 1, "once, and nothing else from the menu")
	scene.window_stack.open_stacked_window(window)
	expect(not window.note_label.visible and window.list.get_child_count() == 7, "no waiting when it opens")
	for board: String in ["season", "streak", "mastery", "hall"]:
		scene.online_events.ev_leaders.emit(Demo.answer(board, "all", "far"))
	expect_eq(_requests.slice(1), [["season", "all"], ["streak", "all"], ["mastery", "all"], ["hall", "all"], ["rich", "all"]], "a fresh one, then the other tabs")
	_press(window.tabs, 3)
	expect_eq(window.list.get_child_count(), 7, "the next tab is ready too")
	window.forget()
	window.on_window_enter()
	_requests.clear()
	scene.online_events.ev_leaders.emit({"error": "offline", "board": "hall", "scope": "all"})
	expect(_requests.is_empty() and window._ahead.is_empty(), "no chain of requests without a connection")
	await _close(scene)


func test_portraits_load_ahead() -> void:
	var old_root := ClubBust.web_root
	var previous := ClubBust._available
	var scene := await _open()
	var window: LeadersWindow = scene.leaders_window
	var busts := window.busts
	busts.want([35, 36])
	expect(busts._loading < 0 and busts._queue.is_empty(), "nothing to download outside the web")
	scene.window_stack.open_stacked_window(scene.home_window)
	ClubBust.web_root = "http://127.0.0.1:1/"
	ClubBust._available = PackedStringArray(["35", "36", "37"])
	busts.request_completed.disconnect(busts._received) # only the replies given here count
	var rows: Array = [35, 1, 36, 37].map(func(id: int) -> Dictionary: return {"avatar": id, "score": 1})
	window.setup({"board": "season", "scope": "all", "rows": rows})
	expect_eq([busts._loading, busts._queue], [35, [1, 36]], "the three of the podium")
	busts.cancel_request()
	busts._received(HTTPRequest.RESULT_SUCCESS, 200, [], FileAccess.get_file_as_bytes(ClubBust.DIRECTORY + "35.webp"))
	expect(not ClubBust.needs_download(35) and busts._loading == 36, "one is kept, the next goes, a built-in one is skipped")
	busts.cancel_request()
	busts._received(HTTPRequest.RESULT_CANT_CONNECT, 0, [], PackedByteArray())
	expect(ClubBust.needs_download(36) and busts._loading < 0, "a failed one is left to its bust")
	scene.window_stack.open_stacked_window(window)
	await _layout()
	var first: ClubBust = window.podiums[0].places[0].portrait
	expect(first.face.texture.get_height() == 480 and first.face.self_modulate.a == 1.0, "there at once when the window opens")
	ClubBust._cache.erase(35)
	ClubBust.web_root = old_root
	ClubBust._available = previous
	await _close(scene)
