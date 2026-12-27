extends TestCase

## Experience of a finished game on the result (`result.progress`): the octagon, the bar that carries the
## rest over a new level, the cloud, numbers that come late, the still archive, no strangers' numbers.

const Review = preload("res://tests/e2e/xp_review.gd")
static var MARKS := "user://test_xp_%d.cfg" % OS.get_process_id()


func _up() -> Dictionary:
	return Review.shot(Review.point(7, 210, 250), Review.point(8, 25, 275))


func _demo(progress: Variant) -> Dictionary:
	var data: Dictionary = (load("res://src/game/scenes/result/demo_view.tres") as TableView).data.duplicate(true)
	data["game"] = "game-%d" % Time.get_ticks_usec()
	if progress != null:
		data.result["progress"] = progress
	return data


## The scene in a phone-sized viewport; heard cues in its meta.
func _open(data: Dictionary, payload: Dictionary = {}, size: Vector2i = Vector2i(720, 1558)) -> Node:
	var viewport := SubViewport.new()
	viewport.size = size
	tree.root.add_child(viewport)
	var scene: Node = load("res://src/game/scenes/result/result.tscn").instantiate()
	scene.marks_path = MARKS
	scene.match_events = MatchEvents.new()
	scene.online_events = OnlineEvents.new()
	scene.table_view = TableView.new()
	scene.demo_view = TableView.new()
	scene.demo_view.data = data
	viewport.add_child(scene)
	var heard: Array = []
	scene.sfx.ev_played.connect(func(cue: SfxCue, _step: int) -> void: heard.append(cue))
	scene.reward_show.sfx.ev_played.connect(func(cue: SfxCue, _step: int) -> void: heard.append(cue))
	scene.rewards_wait_sec = 0.01 # the profile of the test never learns of the new level
	scene.set_meta("heard", heard)
	scene.initialize(payload if not payload.is_empty() else scene._default_data())
	await _wait()
	return scene


func _again(scene: Node, data: Dictionary) -> void:
	scene.table_view.set_view(data)
	scene.match_events.ev_view.emit(data, [])
	await _wait()


func _wait(frames: int = 5) -> void:
	for i in frames:
		await tree.process_frame


func _drop(scene: Node) -> void:
	scene.deinit()
	scene.get_parent().queue_free()
	await _wait(2)
	if FileAccess.file_exists(MARKS):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(MARKS))


func _shown(scene: Node) -> Array:
	var strip: XpStrip = scene.experience
	return [scene.level_badge.level, strip.gain.text, strip.count.text, snappedf(strip.bar.share, 0.001)]


## Level on the portrait, the words over the bar, the bar.
func _line(scene: Node) -> Array:
	var strip: XpStrip = scene.experience
	return [int(scene.level_badge.number.text), (strip.need_value if strip.need.visible else strip.count).text, strip.bar.share]


## What the line says while the full bar shines before the new level.
func _held(scene: Node) -> Array:
	var strip: XpStrip = scene.experience
	var until := Time.get_ticks_msec() + 4000
	while strip.bar.light.modulate.a == 0.0 and Time.get_ticks_msec() < until:
		await tree.process_frame
	await _wait(3)
	return _line(scene)


## Everything the show changes for a while.
func _moving(scene: Node) -> Array:
	var strip: XpStrip = scene.experience
	var badge: LevelBadge = scene.level_badge
	return [strip.body.modulate.a, badge.modulate.a, strip.gain.scale, strip.custom_minimum_size.y, badge.plate.scale, badge.glow.modulate.a, strip.bar.heat, strip.bar.light.modulate.a, strip.time_left()]


## The same data, every dictionary with its keys the other way round.
static func _turned(value: Variant) -> Variant:
	if value is Array:
		return value.map(func(item: Variant) -> Variant: return _turned(item))
	if not value is Dictionary:
		return value
	var keys: Array = value.keys()
	keys.reverse()
	var out := {}
	for key: Variant in keys:
		out[key] = _turned(value[key])
	return out


func test_a_new_level_carries_the_rest_and_plays_once() -> void:
	var data := _demo(_up())
	var scene := await _open(data)
	expect_eq(_shown(scene), [7, "+0 XP", "210 / 250", 0.84], "it starts from what was")
	expect_eq(scene.winner_names.text, "Вы", "the name, as before the experience")
	expect(not scene.again_button.disabled and not scene.home_button.disabled, "nothing waits for the bar")
	var strip: XpStrip = scene.experience
	var full: Array = []
	strip.ev_level_up.connect(func() -> void: full.append(_line(scene)))
	await tree.create_timer(0.8).timeout
	var tween := strip._tween
	await _again(scene, data.duplicate(true))
	expect(strip._tween == tween, "a repeated view does not start it over")
	await _again(scene, _turned(data))
	expect(strip._tween == tween and tween.is_valid(), "nor the same numbers in another order")
	expect(strip.time_left() > 0.0, "still moving")
	expect_eq(await _held(scene), [7, "250 / 250", 1.0], "the full bar shines on the old level")
	expect(full.is_empty(), "the level has not changed yet")
	await tree.create_timer(strip.time_left() + 1.0).timeout
	expect_eq(full, [[8, "0 / 275", 0.0]], "then the number, the count and the bar change at once, a single time")
	expect_eq(_shown(scene), [8, "+65 XP", "25 / 275", 0.091], "the rest inside the new level")
	var heard: Array = scene.get_meta("heard")
	expect_eq([heard.count(scene.xp_cue), heard.count(scene.reward_show.level_cue)], [1, 1], "each sound once")
	await _again(scene, data)
	expect_eq(strip.time_left(), 0.0, "and nothing after it")
	# The app was closed and opened: the same game comes again.
	var second := await _open(data)
	expect_eq(_shown(second), [8, "+65 XP", "25 / 275", 0.091], "after a reconnect it is still")
	expect_eq(second.get_meta("heard").count(second.xp_cue), 0, "and silent")
	scene.deinit()
	scene.get_parent().queue_free()
	await _drop(second)


func test_an_old_result_does_not_play_again_after_a_newer_one() -> void:
	var a := _demo(_up())
	var b := _demo(_up())
	var played: Array = []
	for data: Dictionary in [a, b, a, b]:
		var scene := await _open(data)
		played.append(scene.experience.time_left() > 0.0)
		scene.deinit()
		scene.get_parent().queue_free()
		await _wait(2)
	expect_eq(played, [true, true, false, false], "A, B, then both are known")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(MARKS))


func test_marks_of_the_recent_games() -> void:
	var xp := ContractMarks.EXPERIENCE
	var config := ConfigFile.new()
	config.set_value(xp, "a", "old") # as an older build wrote it
	config.set_value(xp, "broken", 5)
	config.save(MARKS)
	# A new object each time = the app was started again.
	var first := func(account: String, game: String) -> bool: return ContractMarks.new(MARKS).first_of_recent(xp, account, game)
	expect(not first.call("a", "old"), "the old format is read")
	expect(first.call("a", "A") and first.call("a", "B"), "new games")
	expect(not first.call("a", "A") and not first.call("a", "old"), "A after B is known, the old one too")
	expect(first.call("b", "A") and not first.call("b", "A"), "another account has its own list")
	expect(first.call("broken", "A") and not first.call("broken", "A"), "a broken value is replaced")
	expect(not first.call("a", ""), "no game, no show")
	for i in ContractMarks.RECENT:
		first.call("a", "g%d" % i)
	config.load(MARKS)
	expect_eq(config.get_value(xp, "a").size(), ContractMarks.RECENT, "the list is bounded")
	expect(not first.call("a", "g0"), "and keeps the newest")
	var marks := ContractMarks.new(MARKS)
	expect(marks.first_time(ContractMarks.PLAYED, "a", "A") and marks.first_time(ContractMarks.PLAYED, "a", "B") and marks.first_time(ContractMarks.PLAYED, "a", "A"), "the other marks keep only the last value")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(MARKS))


func test_a_broken_show_leaves_nothing_behind() -> void:
	var data := _demo(null)
	var scene := await _open(data)
	var strip: XpStrip = scene.experience
	var calm := [1.0, 1.0, Vector2.ONE, strip.line_height, Vector2.ONE, 0.0, 0.0, 0.0, 0.0]
	await _again(scene, data)
	var late := data.duplicate(true)
	late.result["progress"] = _up()
	await _again(scene, late)
	expect(strip.body.modulate.a < 1.0, "it is opening")
	await _again(scene, data)
	expect(not strip.visible and not scene.level_badge.visible, "taken away in the middle of it")
	expect_eq(_moving(scene), calm, "everything is back in its place")
	await tree.create_timer(0.5).timeout
	expect_eq(_moving(scene), calm, "and no forgotten tween moves it")
	await _again(scene, late)
	expect_eq(_shown(scene), [8, "+65 XP", "25 / 275", 0.091], "the same game comes back without a second show")
	await _drop(scene)
	# Other numbers of the same game while the gain is still popping and while the new level shines.
	for on_level: bool in [false, true]:
		data = _demo(_up())
		scene = await _open(data)
		strip = scene.experience
		await (strip.ev_level_up if on_level else strip.ev_fill)
		await _wait(3)
		data = data.duplicate(true)
		data.result["progress"] = Review.shot(Review.point(7, 210, 250), Review.point(8, 20, 275), [["finish", 30], ["place", 20, 2], ["caught", 10, 2]])
		await _again(scene, data)
		expect_eq(_shown(scene), [8, "+60 XP", "20 / 275", 0.073], "the newer numbers, at once")
		expect_eq(_moving(scene), calm, "nothing of the old show is left")
		await tree.create_timer(0.6).timeout
		expect_eq(_shown(scene), [8, "+60 XP", "20 / 275", 0.073], "and it does not come back")
		await _drop(scene)


func test_broken_numbers_show_nothing_and_leave_no_mark() -> void:
	var good := _up()
	expect(ProgressShot.of(good) != null, "the sample itself is right")
	expect(ProgressShot.of(JSON.parse_string(JSON.stringify(good))).same_as(ProgressShot.of(good)), "JSON brings floats")
	for broken: Variant in [null, 5, [], {}, {"xp": 5}, {"xp": 5, "before": {}, "after": {}}, {"xp": 0, "prestige": 0, "before": {}, "after": {}}]:
		expect(ProgressShot.of(broken) == null, "nothing to show: %s" % [broken])
	for change: Array in [["xp", "65"], ["xp", -65], ["xp", 6.5], ["xp", NAN], ["xp", INF], ["xp", true], ["prestige", null], ["max", true], ["max", 0], ["parts", null], ["parts", [5]],
			["parts", [{"id": "finish"}]], ["parts", [{"id": "place", "xp": 20}]], ["parts", [{"id": "caught", "xp": 5, "count": 0}]], ["before", null], ["after", []]]:
		var bad := good.duplicate(true)
		bad[change[0]] = change[1]
		expect(ProgressShot.of(bad) == null, "refused: %s" % [change])
	for side: String in ["before", "after"]:
		for change: Array in [["level", 0], ["level", 7.5], ["level", "7"], ["xp", 300], ["xp", 275 if side == "after" else 250], ["xp", -1], ["xpNeed", 0], ["xpNeed", null], ["prestigeNeed", -1], ["prestige", "0"]]:
			var bad := good.duplicate(true)
			bad[side][change[0]] = change[1]
			expect(ProgressShot.of(bad) == null, "refused: %s %s" % [side, change])
	for pair: Array in [
			[Review.point(8, 10, 275), Review.point(7, 75, 250), "a level lost"],
			[Review.point(8, 10, 275), Review.point(8, 75, 300), "another threshold of the same level"],
			[Review.point(8, 75, 275), Review.point(8, 10, 275), "experience lost"],
			[Review.point(8, 10, 275, 0, 9), Review.point(8, 75, 275, 0, 3), "prestige lost"],
			[Review.point(100, 0, 0), Review.point(101, 0, 0), "a level after the last one"],
			[Review.point(99, 0, 1075), Review.point(100, 5, 0), "experience in the last level"]]:
		expect(ProgressShot.of(Review.shot(pair[0], pair[1])) == null, pair[2])
	for pair: Array in [
			[Review.point(90, 1040, 1075, 50, 20), Review.point(90, 1075, 1075, 50, 20), 0, "full, waits for prestige"],
			[Review.point(90, 1075, 1075, 50, 20), Review.point(90, 1075, 1075, 50, 20), 0, "still waits"],
			[Review.point(12, 20, 375), Review.point(12, 20, 375, 0, 12), 12, "prestige alone"],
			[Review.point(100, 0, 0), Review.point(100, 0, 0), 0, "the last level"]]:
		expect(ProgressShot.of(Review.shot(pair[0], pair[1], [] if pair[2] > 0 else [["finish", 30]], pair[2])) != null, pair[3])
	var data := _demo({"xp": 5, "before": {}, "after": {}})
	var scene := await _open(data)
	expect(not scene.experience.visible and not scene.level_badge.visible, "the screen lives without them")
	expect(not FileAccess.file_exists(MARKS) or ContractMarks.new(MARKS).first_of_recent(ContractMarks.EXPERIENCE, scene.profile.user_id, data.game), "and the game is not marked")
	data = data.duplicate(true)
	data.result["progress"] = _up()
	DirAccess.remove_absolute(ProjectSettings.globalize_path(MARKS))
	await _again(scene, data)
	expect(scene.experience.time_left() > 0.0, "the right ones still play")
	await _drop(scene)


func test_the_cloud_explains_and_moves_nothing() -> void:
	var scene := await _open(_demo(_up()), {}, Vector2i(720, 1280))
	var strip: XpStrip = scene.experience
	var before: Array = [scene.hero.get_global_rect(), scene.places_box.get_global_rect(), strip.get_global_rect()]
	expect(strip.tap.size.y >= 88.0, "room for a finger")
	expect_eq(swipe_blockers(scene.scroll), [] as Array[String], "a swipe over it scrolls")
	await finger(strip.tap, 0.0)
	await _wait()
	expect(strip.hint.visible, "a tap opens the cloud, even while the bar moves")
	expect_eq(strip.hint.text, "Партия сыграна  +30\n2 место  +20\nРаскрытый блеф × 3  +15", "every reason, 65 in all")
	expect_eq([scene.hero.get_global_rect(), scene.places_box.get_global_rect(), strip.get_global_rect()], before, "nothing moves")
	await finger(strip.tap, 0.0)
	expect(not strip.hint.visible, "a second tap closes it")
	await _drop(scene)


func test_numbers_that_come_late() -> void:
	for size: Vector2i in [Vector2i(720, 1280), Vector2i(720, 1558)]:
		var data := _demo(null)
		data.result.erase("personalStats")
		data.result.erase("moment")
		var scene := await _open(data, {}, size)
		var refreshed: Array = []
		scene.online_events.ev_refresh_profile.connect(func() -> void: refreshed.append(true))
		expect(not scene.experience.visible and not scene.level_badge.visible, "no guesses before the server's word")
		var rows: Rect2 = scene.places_box.get_global_rect()
		await _again(scene, data)
		data = data.duplicate(true)
		data.result["progress"] = _up()
		await _again(scene, data)
		expect(scene.experience.visible and scene.experience.time_left() > 0.0, "it plays when it comes")
		expect_eq(scene.places_box.get_global_rect(), rows, "the rows stay under the finger")
		await tree.create_timer(scene.experience.time_left() + 0.4).timeout
		expect_eq(_shown(scene), [8, "+65 XP", "25 / 275", 0.091], "to the end")
		expect_eq(scene.places_box.get_global_rect(), rows, "and stay")
		await _again(scene, data)
		expect_eq(refreshed.size(), 1, "the level in the menu is asked for once")
		await _drop(scene)


func test_prestige_the_last_level_and_an_absent_player() -> void:
	var scene := await _open(_demo(Review.shot(Review.point(90, 1040, 1075, 50, 20), Review.point(90, 1075, 1075, 50, 20))))
	var strip: XpStrip = scene.experience
	await tree.create_timer(strip.time_left() + 0.3).timeout
	expect_eq([scene.level_badge.level, strip.bar.share, strip.need.visible, strip.need_value.text, strip.count.visible], [90, 1.0, true, "20 / 50", false], "a full bar tells what it waits for")
	expect(strip._shot.words().ends_with("Для уровня 91 нужен престиж"), "and the cloud says it in words")
	expect_eq(scene.get_meta("heard").count(scene.reward_show.level_cue), 0, "no new level")
	await _drop(scene)
	scene = await _open(_demo(Review.shot(Review.point(90, 1075, 1075, 50, 40), Review.point(91, 0, 1075, 125, 60), [], 20)))
	strip = scene.experience
	var turns: Array = []
	var note := func() -> void: turns.append(_line(scene))
	strip.ev_level_up.connect(note)
	expect_eq(await _held(scene), [90, "40 / 50", 1.0], "waiting for prestige before the game")
	await tree.create_timer(strip.time_left() + 1.0).timeout
	expect_eq(turns, [[91, "0 / 1 075", 0.0]], "no old crown beside the new level")
	expect_eq(_shown(scene), [91, "+20 престижа", "0 / 1 075", 0.0], "prestige alone opens the level")
	expect_eq(scene.get_meta("heard").count(scene.reward_show.level_cue), 1, "one sound")
	await _drop(scene)
	scene = await _open(_demo(Review.shot(Review.point(99, 1070, 1075, 1625, 2000), Review.point(100, 0, 0, 0, 2000))))
	strip = scene.experience
	turns.clear()
	strip.ev_level_up.connect(func() -> void: turns.append(_line(scene)))
	expect_eq(await _held(scene), [99, "1 075 / 1 075", 1.0], "the edge of the 99th")
	await tree.create_timer(strip.time_left() + 0.3).timeout
	expect_eq(turns, [[100, "Максимум", 1.0]], "the last level is full at once")
	expect_eq(_shown(scene), [100, "+65 XP", "Максимум", 1.0], "the last level stays full")
	await _drop(scene)


func test_several_levels_are_one_step() -> void:
	var scene := await _open(_demo(Review.shot(Review.point(1, 90, 100), Review.point(3, 5, 150), [["finish", 140]])))
	var ups: Array = []
	scene.experience.ev_level_up.connect(func() -> void: ups.append(scene.level_badge.level))
	await tree.create_timer(scene.experience.time_left() + 0.3).timeout
	expect_eq(ups, [3], "one show")
	expect_eq(_shown(scene), [3, "+140 XP", "5 / 150", 0.033], "at the final level")
	await _drop(scene)


func test_contracts_wait_for_the_bar() -> void:
	var profile: PlayerProfile = load("res://src/common/player_profile.tres")
	var kept := profile.lesson_done
	profile.lesson_done = true
	var data := _demo(_up())
	data.result["contracts"] = {"day": "2026-12-27", "steps": [{"id": "bluff5", "kind": "bluff", "need": 5, "min": 0, "coins": 5, "before": 2, "after": 5}]}
	var scene := await _open(data)
	expect(scene.contract_strip.visible, "both are here")
	await tree.create_timer(maxf(0.0, scene.experience.time_left() - 0.15)).timeout
	expect_eq(scene.contract_strip.cells[0].count.text, "2/5", "the goals have not moved yet")
	await tree.create_timer(0.9).timeout
	expect(scene.reward_show.is_open() and not scene.contract_strip.cells[0].check.visible, "nor while the window of the new level is open")
	scene.reward_show.close()
	await tree.create_timer(0.9).timeout
	expect(scene.contract_strip.cells[0].check.visible, "then they do")
	await _drop(scene)
	profile.lesson_done = kept


func test_the_archive_is_still_and_old_records_stay_as_they_were() -> void:
	var players: Array = []
	for i in 4:
		players.append({"name": "P%d" % i, "avatar": i, "place": i + 1, "minus": i, "me": i == 1, "coins": 5, "seat": i})
	var record := {"id": "xp-record", "kind": "public", "mode": "quick", "size": 4, "state": "done", "seen": false, "place": 2, "coins": 5,
		"started": 1.0, "ended": 2.0, "players": players, "extra": {"progress": _up()}}
	for seen: bool in [false, true]:
		record["seen"] = seen
		var scene := await _open({}, {"record": record})
		expect_eq(_shown(scene), [8, "+65 XP", "25 / 275", 0.091], "at once as it ended")
		await tree.create_timer(0.9).timeout
		var heard: Array = scene.get_meta("heard")
		expect(scene.experience.time_left() == 0.0 and not scene.xp_cue in heard and not scene.reward_show.level_cue in heard, "no motion, no sound")
		scene.experience.tap.pressed.emit()
		expect(scene.experience.hint.visible, "the reasons are kept too")
		await _drop(scene)
	record["extra"] = {}
	var old := await _open({}, {"record": record})
	expect(not old.experience.visible and not old.level_badge.visible, "nothing made up")
	expect(old.hero.vertical, "the old look")
	await _drop(old)


func test_only_the_own_final_result_shows_it() -> void:
	var data := _demo(_up())
	data.me = -1
	data.erase("own")
	var scene := await _open(data)
	expect(not scene.experience.visible and not scene.level_badge.visible, "a stranger's table")
	await _drop(scene)
	data = _demo(_up())
	data.result.erase("final")
	scene = await _open(data)
	expect(not scene.experience.visible, "not before the end")
	await _drop(scene)
	var newer := _up()
	newer["parts"].append({"id": "later", "xp": 7.0})
	expect(ProgressShot.of(newer).words().ends_with("Бонус  +7"), "a reason of a newer server")
