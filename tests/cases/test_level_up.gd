extends TestCase

## «Новый уровень»: the window (one show, a tap that only finishes it, one sound, a refusal), which rewards it
## tells of, their confirmation, «Позже», and where it may come up: the live result and the quiet menu.

const Sync = preload("res://tests/cases/test_history_sync.gd")
const XpCase = preload("res://tests/cases/test_xp_result.gd")
const SEEN := "user://test_level_up_seen.cfg"
const GUEST := {"level": 3, "kind": "title", "id": "guest"}
const REGULAR := {"level": 5, "kind": "title", "id": "regular"}
const SHARPER := {"level": 10, "kind": "title", "id": "sharper"}
const LATER_KIND := {"level": 9, "kind": "hologram", "id": "x"}
const LATER_ID := {"level": 9, "kind": "title", "id": "of_a_newer_server"}


func _wait(frames: int = 4) -> void:
	for i in frames:
		await tree.process_frame


func _profile(items: Array, fresh: Array, extra: Dictionary = {}) -> PlayerProfile:
	var profile := PlayerProfile.new()
	profile.signed_in = true
	profile.apply(_answer(items, fresh, extra))
	return profile


func _answer(items: Array, fresh: Array, extra: Dictionary = {}) -> Dictionary:
	var data := {"user_id": "u", "named": true, "visited": true, "lesson_done": true, "level": 10, "avatar": 1,
		"level_items": items, "new_rewards": fresh, "title": "", "title_auto": true}
	data.merge(extra, true)
	return data


## The show alone over a phone; `told` gathers what goes to the server.
func _show(profile: PlayerProfile, size: Vector2i = Vector2i(720, 1558)) -> RewardShow:
	var viewport := SubViewport.new()
	viewport.size = size
	tree.root.add_child(viewport)
	var show: RewardShow = load("res://src/game/scenes/reward_show/reward_show.tscn").instantiate()
	viewport.add_child(show)
	show.setup(profile, OnlineEvents.new())
	var told := {"seen": [], "titles": [], "closed": 0, "sounds": 0}
	show.online_events.ev_rewards_seen.connect(func(keys: Array[String]) -> void: told["seen"].append(keys.duplicate()))
	show.online_events.ev_apply_reward_title.connect(func(id: String, request: RefCounted) -> void:
		told["titles"].append(id)
		told["request"] = request)
	show.online_events.ev_set_title.connect(func(id: String) -> void: told["titles"].append(id))
	show.ev_closed.connect(func() -> void: told["closed"] += 1)
	show.sfx.ev_played.connect(func(_cue: SfxCue, _step: int) -> void: told["sounds"] += 1)
	show.set_meta("told", told)
	return show


func _drop(show: RewardShow) -> void:
	show.get_parent().queue_free()
	await _wait(2)


func test_one_reward_is_shown_and_put_on() -> void:
	var show := _show(_profile([GUEST, SHARPER], ["title:sharper"]))
	var told: Dictionary = show.get_meta("told")
	show.show_level(10)
	var window := show.window
	expect(window.is_open() and window.is_playing(), "it appears")
	expect_eq(told["seen"], [], "nothing is confirmed before the reward is on screen")
	await tree.create_timer(1.75).timeout
	expect(not window.is_playing() and not window.catcher.visible, "at rest, buttons free")
	expect_eq([told["seen"], told["sounds"]], [[["title:sharper"]], 1], "confirmed once, one sound")
	expect_eq([window.number.text, window.caption.text, window.reward_name.text, window.primary.text, window.choice.visible], ["10", "Новый титул", "Шулер", "Применить", false], "words")
	window.primary.pressed.emit()
	window.primary.pressed.emit()
	expect_eq([told["titles"], window.primary.disabled, window.is_open()], [["sharper"], true, true], "one request for two presses, it waits for the answer")
	var card := window.card.size
	var old: RefCounted = told["request"]
	show.online_events.ev_reward_title_result.emit(show.get_meta("told")["request"], false)
	await _wait()
	expect(window.error.visible and not window.primary.disabled and window.card.size == card, "a refusal is said inside, nothing moves")
	window.primary.pressed.emit()
	show.online_events.ev_title_saved.emit()
	show.online_events.ev_reward_title_result.emit(old, true)
	show.online_events.ev_reward_title_result.emit(old, false)
	expect(window.is_open() and window.primary.disabled, "only the current attempt can finish")
	show.online_events.ev_reward_title_result.emit(told["request"], true)
	expect_eq([told["titles"].size(), window.is_open(), told["closed"]], [2, false, 1], "saved: closed")
	await tree.create_timer(0.3).timeout
	expect(not window.visible, "gone")
	await _drop(show)


func test_a_tap_only_finishes_the_show() -> void:
	var show := _show(_profile([SHARPER], ["title:sharper"]))
	var told: Dictionary = show.get_meta("told")
	show.show_level(10)
	await _wait()
	var rest := [Vector2.ONE, 1.0]
	await finger(show.window.primary, 0.0)
	expect(not show.window.is_playing() and show.window.is_open(), "finished, still here")
	expect_eq([told["titles"], told["seen"], told["sounds"]], [[], [["title:sharper"]], 1], "no button was pressed, the reward and the sound are not lost")
	expect_eq([show.window.emblem.scale, show.window.actions.modulate.a], rest, "everything in its place")
	expect(not show.window.flash.visible and not show.window.burst.visible, "no light left over")
	await tree.create_timer(1.7).timeout
	expect_eq([told["seen"].size(), told["sounds"]], [1, 1], "nothing comes later")
	await finger(show.window.primary, 0.0)
	expect_eq(told["titles"], ["sharper"], "the next tap is a press")
	await _drop(show)


func test_later_keeps_the_title_worn_before() -> void:
	for case: Array in [
		[{"title_auto": true, "title": "regular"}, [], "later never sends a title request"],
		[{"title": "", "title_auto": false}, [], "taken off on purpose: nothing to keep"],
		[{"title": "guest", "title_auto": false}, [], "chosen: nothing to keep"]]:
		var show := _show(_profile([GUEST, REGULAR, SHARPER], ["title:sharper"], case[0]))
		show.show_level(10)
		show.window.finish()
		show.window.later.pressed.emit()
		expect_eq([show.get_meta("told")["titles"], show.is_open()], [case[1], false], case[2])
		await _drop(show)
	var first := _show(_profile([SHARPER], ["title:sharper"]))
	first.show_level(10)
	first.window.finish()
	first.window.later.pressed.emit()
	expect_eq(first.get_meta("told")["titles"], [], "the first title of all: none was worn")
	await _drop(first)


func test_several_rewards_and_none() -> void:
	var show := _show(_profile([SHARPER, GUEST, REGULAR], ["title:regular", "title:sharper", "title:guest"]))
	show.show_level(10)
	var window := show.window
	window.finish()
	await _wait()
	expect_eq(show.get_meta("told")["seen"], [["title:sharper"]], "only the preview was visible")
	expect_eq([window.tokens.get_child_count(), window.reward_name.text], [3, "Шулер"], "the highest first")
	(window.tokens.get_child(1) as Button).pressed.emit()
	(window.tokens.get_child(1) as Button).pressed.emit()
	expect_eq(show.get_meta("told")["seen"], [["title:sharper"], ["title:regular"]], "only newly previewed rewards, once")
	expect_eq(window.reward_name.text, "Завсегдатай", "another one to look at")
	window.primary.pressed.emit()
	expect_eq(show.get_meta("told")["titles"], ["regular"], "the chosen one is put on")
	await _drop(show)
	show = _show(_profile([GUEST], []))
	expect(not show.show_waiting() and not show.is_open(), "nothing waits")
	show.show_level(7)
	show.window.finish()
	await _wait()
	expect_eq([show.window.reward.visible, show.window.later.visible, show.window.primary.text], [false, false, "Дальше"], "a level without a reward")
	show.window.primary.pressed.emit()
	expect_eq([show.is_open(), show.get_meta("told")["seen"], show.get_meta("told")["titles"]], [false, [], []], "just closed")
	await _drop(show)


## Dozens of rewards at once (an old account, a jump of the level) may not come back one by one.
func test_leaving_the_window_confirms_all_it_held() -> void:
	var items: Array = []
	var fresh: Array = []
	for level in range(1, 101):
		items.append({"level": level, "kind": "chips", "id": "l%d" % level, "amount": 25})
		fresh.append("chips:l%d" % level)
	var show := _show(_profile([], fresh, {"level_grants": items}))
	var told: Dictionary = show.get_meta("told")
	show.show_waiting()
	var window := show.window
	window.finish()
	await _wait(6)
	expect_eq(told["seen"], [["chips:l100"]], "only the preview so far")
	var card := window.card.get_global_rect()
	var inside := card.grow_individual(-20.0, 0.0, -20.0, 0.0)
	var strip := window.strip.get_global_rect()
	expect(strip.position.x >= inside.position.x and strip.end.x <= inside.end.x, "the tokens stay off the frame: %s in %s" % [strip, card])
	expect(strip.grow(1.0).encloses((window.tokens.get_child(99) as Control).get_global_rect()), "the chosen token is in sight")
	var font_size := window.caption.get_theme_font_size("font_size")
	var wide := window.caption.get_theme_font("font").get_string_size(window.caption.text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
	expect(wide <= window.caption.custom_minimum_size.x + 1.0, "the caption keeps to its place: %s" % wide)
	window.primary.pressed.emit()
	expect_eq([told["seen"].size(), told["seen"][1].size()], [2, 99], "the rest is confirmed once the player leaves")
	await _drop(show)
	show = _show(_profile([GUEST, SHARPER], ["title:guest", "title:sharper"]))
	show.show_waiting()
	show.window.finish()
	show.close()
	expect_eq(show.get_meta("told")["seen"], [["title:sharper"]], "closed by something else: the other one waits")
	await _drop(show)


## Two prizes of level 10: told apart by their signs, each with its own action and its own confirmation.
func test_a_title_and_a_reaction_of_one_level() -> void:
	var cake := {"level": 10, "kind": "throw", "id": "cake"}
	var chips := {"level": 9, "kind": "chips", "id": "later", "amount": 300}
	var show := _show(_profile([SHARPER, cake], ["title:sharper", "throw:cake", "chips:later"], {"level_grants": [chips]}))
	show.show_level(10)
	var window := show.window
	window.finish()
	await _wait()
	var signs := window.tokens.get_children().map(func(token: Button) -> Texture2D: return token.icon)
	expect(signs.size() == 3 and signs[0] != signs[1] and null not in signs, "the chips, hat and cake")
	expect_eq([window.reward_name.text, window.primary.text, window.later.visible], ["Торт", "Дальше", false], "a reaction works by itself")
	expect(window.preview_box.get_child_count() == 1 and not window.person.visible, "it is shown at work")
	(window.tokens.get_child(1) as Button).pressed.emit()
	expect_eq([window.primary.text, window.person.visible, window.picture.visible, window.preview_box.get_child_count()], ["Применить", true, false, 0], "the title keeps the portrait, its hat is only a sign")
	(window.tokens.get_child(0) as Button).pressed.emit()
	expect_eq(window.reward_name.text, "+300 фишек", "the amount received")
	expect_eq(show.get_meta("told")["seen"], [["throw:cake"], ["title:sharper"], ["chips:later"]], "each confirmed when seen")
	await _drop(show)


func test_unknown_rewards_wait_for_a_newer_version() -> void:
	var fresh := ["hologram:x", "title:of_a_newer_server", "title:sharper"]
	var show := _show(_profile([LATER_KIND, LATER_ID, SHARPER], fresh))
	show.show_level(10)
	show.window.finish()
	expect_eq(show.get_meta("told")["seen"], [["title:sharper"]], "only what was shown is confirmed")
	await _drop(show)


func test_another_account_closes_the_window() -> void:
	var profile := _profile([SHARPER], ["title:sharper"])
	var show := _show(profile)
	show.show_level(10)
	profile.apply(_answer([], [], {"user_id": "other"}))
	show.window.finish()
	await tree.create_timer(0.3).timeout
	expect(not show.window.visible, "not their reward")
	expect_eq([show.get_meta("told")["seen"], show.get_meta("told")["titles"]], [[], []], "nothing is told in their name")
	await _drop(show)


func test_an_answer_lost_on_the_way_is_understood() -> void:
	var profile := _profile([SHARPER], ["title:sharper"])
	var show := _show(profile)
	show.show_level(10)
	show.window.finish()
	show.window.primary.pressed.emit()
	show.online_events.ev_reward_title_result.emit(show.get_meta("told")["request"], false)
	profile.apply(_answer([SHARPER], [], {"title": "sharper", "title_auto": false}))
	expect(not show.is_open(), "the refreshed profile wears it")
	await _drop(show)


func test_it_fits_every_screen() -> void:
	for size: Vector2i in [Vector2i(720, 1280), Vector2i(720, 1558), Vector2i(2048, 1280), Vector2i(960, 1280), Vector2i(720, 1000)]:
		var show := _show(_profile([GUEST, REGULAR, SHARPER], ["title:regular", "title:sharper", "title:guest"]), size)
		show.show_level(100)
		show.window.finish()
		await _wait(6)
		var screen := Rect2(Vector2.ZERO, size)
		expect(screen.encloses(show.window.card.get_global_rect()), "the window inside %s: %s" % [size, show.window.card.get_global_rect()])
		if size.y >= 1280:
			for button: Button in [show.window.primary, show.window.later] + show.window.tokens.get_children():
				expect(button.get_global_rect().size.y >= 88.0, "a finger hits %s at %s" % [button.text, size])
		await _drop(show)


func test_the_lean_is_read_only_on_screen() -> void:
	var show := _show(_profile([SHARPER], ["title:sharper"]))
	var tilt := Tilt.new()
	var window := show.window
	window.tilt.watch(window, false)
	window.tilt = tilt
	expect(not window.is_processing(), "at rest while hidden")
	show.show_level(10)
	window.finish()
	await _wait()
	tilt.lean = Vector2(1.0, -1.0)
	var person := window.person.global_position
	await _wait()
	expect(window.is_processing() and window.city.offset_transform_position == -tilt.lean * window.city_shift, "the city moves against the lean")
	expect_eq(window.person.global_position.x, person.x, "the person stands")
	window.later.pressed.emit()
	await tree.create_timer(0.3).timeout
	expect(not window.is_processing(), "and nobody reads it after")
	await _drop(show)


# ------------------------------------------------------------- the confirmation

func _online() -> Node:
	var online: Node = load("res://src/game/scenes/online/online.gd").new()
	online.online_events = OnlineEvents.new()
	online.online_link = Sync.FakeLink.new()
	online.profile = PlayerProfile.new()
	online.contracts = DailyContracts.new()
	online.notices = Notices.new()
	online.seen_path = SEEN
	online._log = LogChannel.new("online", load("res://src/common/log_settings.tres"))
	online._client = Sync.FakeClient.new()
	return online


func _forget() -> void:
	if FileAccess.file_exists(SEEN):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(SEEN))


func test_reward_confirmation_batches() -> void:
	_forget()
	var online := _online()
	online._refresh_profile()
	online._client.answer("bc_profile", _answer([], []))
	var keys: Array[String] = []
	for i in 401:
		keys.append("title:%d" % i)
	online._on_rewards_seen(keys)
	for start in [0, 200, 400]:
		var calls: Array = online._client.waiting("bc_rewards_seen")
		expect_eq(calls.size(), 1, "one batch at a time")
		if calls.is_empty():
			break
		expect_eq(calls[0].payload["keys"], keys.slice(start, start + 200), "ordered batch")
		online._client.answer("bc_rewards_seen", {"unseen": []})
	expect(online._rewards_unsent.is_empty(), "all batches confirmed")
	online.free()
	_forget()


func test_only_the_unconfirmed_batches_survive_a_restart() -> void:
	_forget()
	var online := _online()
	online._refresh_profile()
	online._client.answer("bc_profile", _answer([], []))
	var keys: Array[String] = []
	for i in 401:
		keys.append("title:%d" % i)
	online._on_rewards_seen(keys)
	online._client.answer("bc_rewards_seen", {"unseen": []})
	online._client.answer("bc_rewards_seen", {"error": "offline"})
	expect_eq(online._rewards_unsent, keys.slice(200), "keep the failed batch and the tail")
	online.free()
	online = _online()
	online._refresh_profile()
	online._client.answer("bc_profile", _answer([], keys.slice(200)))
	for start in [200, 400]:
		var calls: Array = online._client.waiting("bc_rewards_seen")
		expect_eq(calls.size(), 1, "one retry in flight")
		if calls.is_empty():
			break
		expect_eq(calls[0].payload["keys"], keys.slice(start, start + 200), "skip confirmed keys")
		online._client.answer("bc_rewards_seen", {"unseen": []})
	expect(online._rewards_unsent.is_empty(), "remainder confirmed")
	online.free()
	_forget()


func test_a_confirmation_survives_a_lost_connection() -> void:
	_forget()
	var online := _online()
	online._refresh_profile()
	online._client.answer("bc_profile", _answer([SHARPER], ["title:sharper"]))
	expect_eq(online.profile.new_rewards, ["title:sharper"] as Array[String], "told by the server")
	online._refresh_profile() # asked before the window, answered after it
	online._on_rewards_seen(["title:sharper"] as Array[String])
	expect_eq(online.profile.new_rewards, [] as Array[String], "seen: gone at once")
	online._client.answer("bc_profile", _answer([SHARPER], ["title:sharper"]))
	expect_eq(online.profile.new_rewards, [] as Array[String], "an old answer brings nothing back")
	expect_eq(online._client.waiting("bc_rewards_seen").size(), 1, "one confirmation at a time")
	online._client.answer("bc_rewards_seen", {"error": "offline"})
	online.free()
	# The app was started again before the server heard of it.
	online = _online()
	online._refresh_profile()
	online._client.answer("bc_profile", _answer([SHARPER], ["title:sharper"]))
	expect_eq(online.profile.new_rewards, [] as Array[String], "the device remembers")
	expect_eq(online._client.waiting("bc_rewards_seen").size(), 1, "and tells it now")
	online._client.answer("bc_rewards_seen", {"unseen": []})
	expect(online._rewards_unsent.is_empty(), "confirmed")
	online.free()
	online = _online()
	online._refresh_profile()
	online._client.answer("bc_profile", _answer([SHARPER], []))
	expect_eq(online._client.waiting("bc_rewards_seen").size(), 0, "nothing more to tell")
	online.free()
	_forget()


func test_another_account_has_its_own_rewards() -> void:
	_forget()
	var online := _online()
	online._refresh_profile()
	online._client.answer("bc_profile", _answer([SHARPER], ["title:sharper"]))
	online._on_rewards_seen(["title:sharper"] as Array[String])
	online._client.answer("bc_rewards_seen", {"error": "offline"})
	online._forget_session()
	online._refresh_profile()
	online._client.answer("bc_profile", _answer([SHARPER], ["title:sharper"], {"user_id": "other"}))
	expect_eq(online.profile.new_rewards, ["title:sharper"] as Array[String], "theirs is still new")
	expect_eq(online._client.waiting("bc_rewards_seen").size(), 0, "nothing is confirmed in their name")
	online.free()
	_forget()


# ------------------------------------------------------------- the result

func test_over_the_result_after_the_bar() -> void:
	var xp := XpCase.new()
	xp.tree = tree
	var data: Dictionary = xp._demo(xp._up())
	data["kind"] = "public"
	data["mode"] = "quick"
	var kept: PlayerProfile = load("res://src/common/player_profile.tres")
	var level := kept.level
	kept.level = 8
	var scene: Node = await xp._open(data)
	var show: RewardShow = scene.reward_show
	await scene.experience.ev_level_up
	await _wait()
	expect(not show.is_open(), "the bar goes first")
	await tree.create_timer(scene.experience.time_left() + 0.6).timeout
	expect(show.is_open() and show.window.number.text == "8", "then the window with the new level")
	show.window.finish()
	show.window.primary.pressed.emit()
	await tree.create_timer(0.3).timeout
	await xp._again(scene, data.duplicate(true))
	expect(not show.window.visible, "a repeated view does not open it again")
	scene.deinit()
	scene.get_parent().queue_free()
	await _wait(2)
	scene = await xp._open(data) # the same result after a reconnect
	await tree.create_timer(0.5).timeout
	expect(not scene.reward_show.window.visible, "nor the result opened anew")
	await xp._drop(scene)
	# On the way to the next table nothing opens.
	scene = await xp._open(xp._demo(xp._up()))
	await scene.experience.ev_level_up
	scene._leaving = true
	await tree.create_timer(scene.experience.time_left() + 0.6).timeout
	expect(not scene.reward_show.window.visible, "the player has gone on")
	await xp._drop(scene)
	kept.level = level


func test_the_result_waits_for_the_rewards() -> void:
	var xp := XpCase.new()
	xp.tree = tree
	var scene: Node = await xp._open(xp._demo(xp._up()))
	scene.rewards_wait_sec = 0.6
	var profile := PlayerProfile.new()
	profile.level = 7
	scene.profile = profile
	await scene.experience.ev_level_up
	await tree.create_timer(scene.experience.time_left() + 0.45).timeout
	expect(not scene.reward_show.is_open(), "the profile does not know the level yet")
	await tree.create_timer(0.7).timeout
	expect(scene.reward_show.is_open(), "it does not wait forever")
	await xp._drop(scene)


# ------------------------------------------------------------- the menu

func _lobby() -> Node:
	var viewport := SubViewport.new()
	viewport.size = Vector2i(720, 1558)
	tree.root.add_child(viewport)
	var lobby: Node = load("res://src/game/scenes/lobby/lobby.tscn").instantiate()
	lobby.online_events = OnlineEvents.new()
	lobby.profile = PlayerProfile.new()
	lobby.rewards_delay_sec = 0.05
	viewport.add_child(lobby)
	lobby.initialize(lobby._default_data())
	return lobby


func test_missed_rewards_come_up_in_the_quiet_menu() -> void:
	var lobby := _lobby()
	var profile: PlayerProfile = lobby.profile
	profile.signed_in = true
	var show: RewardShow = lobby.reward_show
	var pause := func() -> void: await tree.create_timer(0.15).timeout
	lobby.content.hide()
	profile.apply(_answer([SHARPER], ["title:sharper"]))
	await pause.call()
	expect(not show.is_open(), "not under an open result")
	lobby.content.show()
	lobby.settings_dialog.open_dialog("")
	profile.emit_changed()
	await pause.call()
	expect(not show.is_open(), "not over another window")
	lobby.settings_dialog.close()
	await pause.call()
	expect(show.is_open(), "as soon as the menu is quiet")
	expect_eq([show.window.title.text, show.window.emblem_fan.visible, show.window.number.visible], ["Новая награда", true, false], "no new level is claimed")
	show.window.finish()
	profile.new_rewards.clear() # online does it on the confirmation
	show.window.later.pressed.emit()
	await tree.create_timer(0.4).timeout
	expect(not show.window.visible, "told once")
	profile.apply(_answer([SHARPER, GUEST], ["title:guest"]))
	lobby._finding = true
	await pause.call()
	expect(not show.is_open(), "not while a table is being found")
	lobby.deinit()
	lobby.get_parent().queue_free()
	await _wait(2)
