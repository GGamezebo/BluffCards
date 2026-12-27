extends TestCase

## «Путь игрока»: the model of the levels (what is owned, folded, promised), the window with its preview and the way
## in and out of it through the lobby. Catalogues with many prizes or unknown kinds exist only here. No server.

const Review := preload("res://tests/e2e/player_path_review.gd")
const S := PlayerPath.State

var _asked: Array = []


func _looks() -> RewardSet:
	return load("res://src/common/rewards/reward_set.tres") as RewardSet


func _profile(level: int, xp: int, need: int, title: String = "", more: Dictionary = {}) -> PlayerProfile:
	var profile := PlayerProfile.new()
	profile.apply(Review.data(level, xp, need, title, more))
	return profile


func _path(level: int, xp: int, need: int, title: String = "", more: Dictionary = {}) -> PlayerPath:
	return PlayerPath.of(_profile(level, xp, need, title, more), _looks())


## [key, state] of the prizes of a level.
func _prizes(path: PlayerPath, level: int) -> Array:
	return path.prizes.get(level, []).map(func(prize: Dictionary) -> Array: return [prize["key"], prize["state"]])


## «5» for a level, «11-14» for a range, «11-14+» for an open one.
func _rows(path: PlayerPath, unfolded: Dictionary[int, bool] = {}) -> PackedStringArray:
	var out: PackedStringArray = []
	for row in path.rows(unfolded):
		out.append("%d-%d%s" % [row["from"], row["to"], "+" if row["open"] else ""] if row.has("from") else str(row["level"]))
	return out


# ------------------------------------------------------------- model

func test_the_approved_picture() -> void:
	var path := _path(9, 210, 300, "regular")
	expect_eq(" ".join(_rows(path)), "1 2 3 4 5 6 7 8 9 10 11-14 15 16-100", "rows")
	expect_eq(_prizes(path, 2), [["title:guest", S.IDLE]], "owned, may be put on")
	expect_eq(_prizes(path, 5), [["title:regular", S.WORN]], "worn")
	expect_eq(_prizes(path, 7), [["emoji:wink", S.OPEN]], "a reaction works by itself")
	expect_eq(_prizes(path, 10), [["title:sharper", S.LOCKED], ["throw:cake", S.LOCKED]], "two prizes, two keys")
	expect_eq([path.left_xp, path.prestige_need, path.waits()], [90, 0, false], "the next level is near")


func test_borders_of_the_path() -> void:
	expect_eq(" ".join(_rows(_path(1, 0, 100))), "1 2 3 4 5 6 7 8 9 10 11-14 15 16-100", "level 1")
	expect_eq(_path(1, 0, 100).left_xp, 100, "the first prize")
	var eight := _path(8, 10, 280)
	expect_eq(" ".join(_rows(eight)), "1 2 3 4 5 6 7 8 9 10 11-14 15 16-100", "level 8")
	expect_eq(eight.left_xp, 0, "a prize two levels away has no XP")
	expect_eq(" ".join(_rows(_path(10, 0, 320))), "1 2 3 4 5 6 7 8 9 10 11 12 13 14 15 16-100", "level 10: its neighbour stands alone, three do not fold")
	expect_eq(" ".join(_rows(_path(15, 0, 420))), "1 2 3 4 5 6 7 8 9 10 11 12 13 14 15 16 17-100", "level 15")
	var ninety := _path(90, 21000, 21000, "", {"prestige": 1250, "level_prestige_need": 2000})
	expect_eq(" ".join(_rows(ninety)), "1 2 3 4 5 6 7 8 9 10 11-14 15 16-88 89 90 91 92-100", "level 90")
	expect_eq([ninety.prestige_need, ninety.left_xp], [2000, 0], "prestige is asked for, nothing is promised for 0 XP")
	expect_eq(" ".join(_rows(_path(99, 0, 30000))).get_slice("15 ", 1), "16-97 98 99 100", "level 99")
	var top := _path(100, 0, 0, "", {"level_prestige_need": 9})
	expect_eq(" ".join(_rows(top)).get_slice("15 ", 1), "16-98 99 100", "level 100")
	expect_eq([top.left_xp, top.prestige_need], [0, 0], "nothing after the top")


func test_xp_of_the_next_prize() -> void:
	expect_eq(_path(9, 299, 300).left_xp, 1, "one left")
	expect_eq(_path(9, 300, 300).left_xp, 0, "never «Ещё 0 XP»")
	expect_eq(_path(9, 900, 300).left_xp, 0, "never below zero")
	expect_eq(_path(9, 0, 0).left_xp, 0, "the price is not known")
	expect_eq(_path(9, 10, 300, "", {"prestige": 1, "level_prestige_need": 5}).left_xp, 0, "XP alone would not be enough")
	expect_eq(_path(9, 10, 300, "", {"prestige": 5, "level_prestige_need": 5}).left_xp, 290, "enough prestige")


func test_ownership_is_the_servers() -> void:
	var path := _path(9, 0, 300, "", {"level_items": []})
	expect_eq([_prizes(path, 5), path.waits()], [[["title:regular", S.WAITING]], true], "a level reached gives nothing by itself")
	# Moved in the catalogue, gone from it, given twice.
	path = _path(4, 0, 100, "", {"level_rewards": [{"level": 30, "kind": "title", "id": "guest"}, {"level": 30, "kind": "title", "id": "virtuoso"}, {"level": 30, "kind": "title", "id": "virtuoso"}],
		"level_items": [{"level": 2, "kind": "title", "id": "guest"}, {"level": 3, "kind": "emoji", "id": "wink"}, {"level": 40, "kind": "emoji", "id": "wink"}]})
	expect_eq([_prizes(path, 2), _prizes(path, 3)], [[["title:guest", S.IDLE]], [["emoji:wink", S.OPEN]]], "owned ones stay where they were given")
	expect_eq([_prizes(path, 30), path.prizes.has(40)], [[["title:virtuoso", S.LOCKED]], false], "each key stands once")


func test_strange_catalogues() -> void:
	expect_eq(" ".join(_rows(_path(9, 0, 300, "", {"level_rewards": [], "level_items": []}))), "1-7 8 9 10 11-100", "an empty catalogue still has its levels")
	var path := _path(9, 0, 300, "", {"level_rewards": [{"level": 10, "kind": "pet", "id": "cat"}, {"level": 10, "kind": "emoji", "id": "later"}], "level_items": [{"level": 3, "kind": "pet", "id": "dog"}]})
	expect_eq([path.prizes, path.left_xp], [{} as Dictionary[int, Array], 0], "unknown kinds and ids are not shown nor promised")
	var profile := PlayerProfile.new()
	profile.apply({"user_id": "old", "level": 3, "level_xp": 5, "level_xp_need": 100})
	expect_eq(" ".join(_rows(PlayerPath.of(profile, _looks()))), "1 2 3 4 5-100", "an older server")


func test_ranges_open_and_survive_a_new_level() -> void:
	var unfolded: Dictionary[int, bool] = {}
	for step in range(16, 101):
		unfolded[step] = true
	var rows := _rows(_path(9, 0, 300), unfolded)
	expect_eq([rows[12], rows[13], rows[-1], rows.size()], ["16-100+", "16", "100", 13 + 85], "the lid stays, its levels follow")
	rows = _rows(_path(40, 0, 900), unfolded)
	expect(rows.has("16-38+") and rows.has("42-100+") and rows.has("40"), "both parts stay open around the new level")


func test_a_counted_prize_of_a_later_catalogue() -> void:
	var looks := RewardSet.new()
	looks.looks = _looks().looks.duplicate()
	var chips := AmountLook.new()
	chips.kind = "chips"
	chips.amount_words = "+%d фишек"
	looks.looks.append(chips)
	var gift := {"level": 4, "kind": "chips", "id": "four", "amount": 500}
	var profile := _profile(4, 0, 100, "", {"level_rewards": [gift, {"level": 6, "kind": "chips", "id": "six", "amount": 900}], "level_grants": [gift]})
	var path := PlayerPath.of(profile, looks)
	expect_eq([_prizes(path, 4), _prizes(path, 6)], [[["chips:four", S.OPEN]], [["chips:six", S.LOCKED]]], "paid and to come")
	expect_eq(path.prizes[4][0]["words"], "+500 фишек", "the amount is told")
	expect(not profile.owns("chips:four"), "never part of the inventory")


# ------------------------------------------------------------- window

func _open(profile: PlayerProfile) -> PathWindow:
	var viewport := SubViewport.new()
	viewport.size = Vector2i(720, 1280)
	tree.root.add_child(viewport)
	var window := (load("res://src/game/scenes/lobby/path/path_window.tscn") as PackedScene).instantiate() as PathWindow
	window.profile = profile
	window.online_events = OnlineEvents.new()
	window.tilt = Tilt.new()
	window.preview.tilt = window.tilt
	_asked = []
	window.online_events.ev_apply_reward_title.connect(func(id: String, request: RefCounted) -> void: _asked.append([id, request]))
	window.online_events.ev_rewards_seen.connect(func(_keys: Array) -> void: _asked.append("seen"))
	viewport.add_child(window)
	await window.on_window_enter()
	return window


func _close(window: PathWindow) -> void:
	window.get_parent().queue_free()
	await tree.process_frame


func _row(window: PathWindow, level: int) -> PathRow:
	for row: PathRow in window.rows.get_children():
		if row.level == level:
			return row
	return null


func _look(window: PathWindow, level: int) -> void:
	_row(window, level).button.pressed.emit()
	await tree.create_timer(0.25).timeout


func test_the_list_of_the_window() -> void:
	var profile := _profile(9, 210, 300, "regular")
	var window := await _open(profile)
	var now := _row(window, 9)
	var at := now.position.y + now.mark_y() - window.scroll.scroll_vertical
	expect(absf(at / window.scroll.size.y - window.start_share) < 0.02, "the current level is nearly in the middle (%.2f)" % (at / window.scroll.size.y))
	expect_eq(swipe_blockers(window.scroll), [] as Array[String], "a finger over any row scrolls")
	expect(_row(window, 4).button == null, "an empty level answers nothing")
	for row: PathRow in window.rows.get_children():
		if row.button != null:
			expect(row.button.size.y >= 88.0, "row %d is wide enough for a finger: %.0f" % [row.level, row.button.size.y])
	window.scroll.scroll_vertical = 40
	profile.balance += 1
	profile.emit_changed()
	await tree.process_frame
	expect_eq(window.scroll.scroll_vertical, 40, "news of the profile do not move the list")
	window.scroll.scroll_vertical = 900
	var lid: PathRow = window.rows.get_children().filter(func(r: PathRow) -> bool: return r is PathRange and r.level == 16)[0]
	var top := lid.position.y
	var held := window.scroll.scroll_vertical
	lid.button.pressed.emit()
	await tree.process_frame
	await tree.process_frame
	lid = window.rows.get_children().filter(func(r: PathRow) -> bool: return r is PathRange and r.level == 16)[0]
	expect_eq([lid.position.y, window.scroll.scroll_vertical], [top, held], "the opened range keeps its place under the finger")
	expect(_row(window, 20) != null, "its levels are there")
	await _close(window)


func test_taking_on_and_off() -> void:
	var profile := _profile(9, 210, 300, "regular")
	var window := await _open(profile)
	await _look(window, 2)
	var preview := window.preview
	expect(preview.is_open() and _asked.is_empty(), "looking confirms and applies nothing")
	expect_eq([preview.primary.text, preview.owner_name.text, preview.title.text], ["Применить", "Маша", "Званый гость"], "as the others will see it")
	preview.primary.pressed.emit()
	preview.primary.pressed.emit()
	expect_eq([_asked.size(), _asked[0][0]], [1, "guest"], "a double tap is one request")
	window.online_events.ev_reward_title_result.emit(RefCounted.new(), true)
	expect(preview.is_open(), "an answer to another request is not its")
	window.online_events.ev_reward_title_result.emit(_asked[0][1], false)
	expect(preview.is_open() and preview.error.visible and not preview.primary.disabled, "refused: may be tried again")
	expect_eq([preview.primary.text, profile.title], ["Повторить", "regular"], "nothing has changed")
	preview.primary.pressed.emit()
	profile.title = "guest"
	profile.emit_changed()
	window.online_events.ev_reward_title_result.emit(_asked[1][1], true)
	expect(not preview.is_open(), "saved")
	expect_eq((_row(window, 2) as PathCard).status.texture, (_row(window, 7) as PathCard).status.texture, "the tick has moved to it")
	await tree.create_timer(0.25).timeout
	await _look(window, 2)
	expect_eq(preview.primary.text, "Снять", "the worn one is taken off")
	preview.primary.pressed.emit()
	expect_eq(_asked[2][0], "", "by the empty id")
	# The answer is lost, the profile says that it was saved.
	window.online_events.ev_reward_title_result.emit(_asked[2][1], false)
	profile.title = ""
	profile.emit_changed()
	expect(not preview.is_open() and not window.club_title.visible, "the profile has the last word")
	await _close(window)


func test_what_cannot_be_put_on() -> void:
	var profile := _profile(9, 210, 300, "regular")
	var window := await _open(profile)
	await _look(window, 10)
	var preview := window.preview
	expect_eq([preview.primary.visible, preview.later.visible, preview.status_label.text, preview.tokens.get_child_count()], [false, true, "Откроется на уровне 10", 2], "locked, two to look at")
	(preview.tokens.get_child(1) as Button).pressed.emit()
	expect_eq([preview.shown_key(), preview.primary.visible, preview.preview_box.get_child_count()], ["throw:cake", false, 1], "the cake shows itself, nothing to press")
	preview.later.pressed.emit()
	await tree.create_timer(0.25).timeout
	await _look(window, 7)
	expect_eq([preview.primary.visible, preview.preview_box.get_child_count()], [false, 1], "an owned reaction has no slot")
	preview.close()
	profile.title_choice = false
	await tree.create_timer(0.25).timeout
	await _look(window, 2)
	expect(not preview.primary.visible, "an older server saves no choice")
	expect(_asked.is_empty(), "nothing was sent")
	await _close(window)


func test_another_account_and_no_data() -> void:
	var profile := _profile(9, 210, 300, "regular")
	var window := await _open(profile)
	await _look(window, 2)
	window.preview.primary.pressed.emit()
	var old: RefCounted = _asked[0][1]
	profile.apply(Review.data(1, 0, 100, "", {"user_id": "other", "name": "Другой"}))
	expect(not window.preview.is_open(), "the preview of the first account is gone")
	expect_eq([(_row(window, 2) as PathCard).line.visible, window.club_title.visible], [true, false], "the path is of the second one")
	await tree.create_timer(0.25).timeout
	await _look(window, 2)
	window.online_events.ev_reward_title_result.emit(old, true)
	expect(window.preview.is_open(), "a late answer closes nothing of the second one")
	var again := [0]
	window.online_events.ev_refresh_profile.connect(func() -> void: again[0] += 1)
	profile.signed_in = false
	profile.emit_changed()
	expect(window.empty.visible and not window.list.visible and window.back.is_visible_in_tree(), "no data: the way out and a retry")
	window.retry.pressed.emit()
	expect_eq(again[0], 1, "asked again")
	await _close(window)


func test_a_prize_on_its_way_asks_the_server_once() -> void:
	var profile := _profile(9, 210, 300, "")
	var window := await _open(profile)
	var asked := [0]
	window.online_events.ev_refresh_profile.connect(func() -> void: asked[0] += 1)
	for i in 3:
		profile.apply(Review.data(10, 0, 320, "", {"level_items": []}))
	expect_eq(asked[0], 1, "once per visit")
	await _look(window, 10)
	expect(not window.preview.primary.visible, "not given yet: cannot be put on")
	await _close(window)


func test_preview_tracks_key_after_catalogue_refresh() -> void:
	var a := {"kind": "title", "id": "guest", "level": 10}
	var b := {"kind": "title", "id": "regular", "level": 10}
	var profile := _profile(10, 0, 325, "", {"level_items": [a, b], "level_rewards": [a, b]})
	var window := await _open(profile)
	await _look(window, 10)
	var preview := window.preview
	profile.apply(Review.data(10, 0, 325, "", {"level_items": [b, a], "level_rewards": [b, a]}))
	expect_eq([preview.shown_key(), preview.title.text], ["title:guest", "Званый гость"], "selection follows identity")
	profile.apply(Review.data(10, 0, 325, "", {"level_items": [a], "level_rewards": [a]}))
	expect(not preview.choice.visible and preview.shown_key() == "title:guest", "one prize remains")
	profile.apply(Review.data(10, 0, 325, "", {"level_items": [b, a], "level_rewards": [b, a]}))
	expect_eq(preview.tokens.get_child_count(), 2, "new choices appear")
	preview.primary.pressed.emit()
	expect_eq(_asked[0][0], "guest", "only the visible prize is applied")
	profile.apply(Review.data(10, 0, 325, "", {"level_items": [b], "level_rewards": [b]}))
	expect(not preview.is_open(), "removed selection closes the preview")
	await _close(window)


func test_seven_prizes_of_one_level() -> void:
	var seven: Array = Review.CATALOGUE.map(func(item: Dictionary) -> Dictionary: return {"level": 10, "kind": item["kind"], "id": item["id"]})
	var window := await _open(_profile(10, 0, 320, "guest", {"level_rewards": seven, "level_items": seven.slice(0, 3)}))
	var card := _row(window, 10) as PathCard
	expect_eq([card.rest.visible, card.rest.text, card.row.get_child_count(), card.status.visible], [true, "+4", 5, false], "three pictures with their own signs and the rest counted")
	expect(card.line.visible and card.glow.visible and card.mark_glow.visible, "the current level lights its card, the number stands once")
	await _look(window, 10)
	expect_eq(window.preview.tokens.get_child_count(), 7, "all to choose from")
	await _close(window)


# ------------------------------------------------------------- lobby

func _cancel(viewport: Viewport) -> void:
	for pressed in [true, false]:
		var key := InputEventAction.new()
		key.action = &"ui_cancel"
		key.pressed = pressed
		viewport.push_input(key)


func test_in_and_out_of_the_account() -> void:
	var viewport := SubViewport.new()
	viewport.size = Vector2i(720, 1280)
	tree.root.add_child(viewport)
	var lobby: Node = load("res://src/game/scenes/lobby/lobby.tscn").instantiate()
	lobby.online_events = OnlineEvents.new()
	lobby.profile = _profile(1, 0, 100, "", {"named": true, "lesson_done": true, "completed_games": 2, "visited": true})
	lobby.marks_path = "user://test_path_marks.cfg"
	var found := [0]
	lobby.online_events.ev_find_table.connect(func(_mode: String, _size: int, _fee: int) -> void: found[0] += 1)
	viewport.add_child(lobby)
	lobby.initialize({})
	var path: PathWindow = lobby.path_window
	var account: AccountWindow = lobby.account_window
	expect(not path.visible, "closed at first")
	lobby.window_stack.open_stacked_window(account)
	account.level_button.pressed.emit()
	await tree.create_timer(0.1).timeout
	expect(path.visible and not account.visible, "the line of the level opens the path from level 1")
	await _look(path, 2)
	_cancel(viewport)
	expect(not path.preview.is_open() and path.visible, "«Назад» closes the preview first")
	await tree.create_timer(0.25).timeout
	_cancel(viewport)
	expect(not path.visible and account.visible, "then the path, back to the account")
	account.level_button.pressed.emit()
	path.back.pressed.emit()
	expect(account.visible, "the arrow does the same")
	account.level_button.pressed.emit()
	await _look(path, 2)
	var tap := InputEventMouseButton.new()
	tap.button_index = MOUSE_BUTTON_LEFT
	path.preview.scrim.gui_input.emit(tap)
	expect(not path.preview.is_open() and path.visible, "a tap beside the card closes only it")
	path.play.pressed.emit()
	expect(lobby.home_window.visible and not path.visible and not account.visible, "«Играть» leads to the tables")
	expect_eq(found[0], 0, "and looks for none by itself")
	await tree.process_frame
	lobby.deinit()
	viewport.queue_free()
	await tree.process_frame
