extends TestCase

## Dev window: shown only in a dev build on a server with the dev flag, one command at a time, a higher level
## brings «Новый уровень».

const Sync = preload("res://tests/cases/test_history_sync.gd")


func _lobby(dev_build: bool) -> Node:
	var viewport := SubViewport.new()
	viewport.size = Vector2i(720, 1558)
	tree.root.add_child(viewport)
	var lobby: Node = load("res://src/game/scenes/lobby/lobby.tscn").instantiate()
	lobby.online_events = OnlineEvents.new()
	lobby.profile = PlayerProfile.new()
	lobby.platform_caps = PlatformCaps.new()
	lobby.platform_caps.dev_build = dev_build
	viewport.add_child(lobby)
	lobby.initialize(lobby._default_data())
	return lobby


func _drop(lobby: Node) -> void:
	lobby.deinit()
	lobby.get_parent().queue_free()
	await tree.process_frame


func _answer(extra: Dictionary = {}) -> Dictionary:
	var data := {"user_id": "u", "named": true, "visited": true, "lesson_done": true, "level": 3, "dev": true}
	data.merge(extra, true)
	return data


func test_both_flags_are_needed() -> void:
	var lobby := _lobby(false)
	lobby.profile.apply(_answer())
	expect(not lobby.dev_button.visible, "a store build never shows it")
	await _drop(lobby)
	lobby = _lobby(true)
	expect(not lobby.dev_button.visible, "nothing before the server speaks")
	lobby.profile.apply(_answer({"dev": false}))
	expect(not lobby.dev_button.visible, "a server without the flag")
	lobby.profile.apply(_answer())
	expect(lobby.dev_button.visible, "both flags")
	lobby.dev_button.pressed.emit()
	expect(lobby.dev_dialog.visible, "it opens")
	var without := _answer()
	without.erase("dev")
	lobby.profile.apply(without)
	expect(not lobby.dev_button.visible and not lobby.dev_dialog.visible, "the flag is gone: so is the window")
	await _drop(lobby)


func test_one_command_at_a_time_and_a_new_level() -> void:
	var lobby := _lobby(true)
	var sent: Array = []
	lobby.online_events.ev_dev.connect(func(op: String, value: int) -> void: sent.append([op, value]))
	lobby.profile.apply(_answer())
	lobby.dev_button.pressed.emit()
	var dialog: DevDialog = lobby.dev_dialog
	expect(dialog._buttons.size() >= 15 and dialog._buttons.all(func(b: DevAction) -> bool: return not b.op.is_empty()), "every button has its command")
	for frame in 3:
		await tree.process_frame
	expect_eq(swipe_blockers(dialog.scroll), [] as Array[String], "a finger scrolls over the buttons")
	dialog.actions.get_node("Chips/B1").pressed.emit()
	expect_eq(sent, [["chips", 1000]], "the command goes out")
	expect(dialog._buttons.all(func(b: DevAction) -> bool: return b.disabled), "locked until the answer")
	lobby.profile.apply(_answer({"balance": 2000}))
	lobby.online_events.ev_dev_answer.emit("chips", "")
	expect(dialog.visible and not dialog._buttons[0].disabled, "ready for the next one")
	expect("2 000" in dialog.state_label.text.replace(" ", " "), "the new balance: " + dialog.state_label.text)
	dialog.actions.get_node("Level/B2").pressed.emit()
	lobby.online_events.ev_dev_answer.emit("level_add", "busy")
	expect(dialog.visible and not dialog._buttons[0].disabled and not lobby.reward_show.is_open(), "a refusal changes nothing")
	dialog.actions.get_node("Level/B2").pressed.emit()
	lobby.profile.apply(_answer({"level": 4}))
	lobby.online_events.ev_dev_answer.emit("level_add", "")
	expect(not dialog.visible and lobby.reward_show.is_open(), "a higher level is celebrated")
	expect_eq(lobby.reward_show.window.number.text, "4", "with its number")
	await _drop(lobby)


func test_the_profile_is_read_before_the_answer() -> void:
	var sync := Sync.new()
	sync.tree = tree
	var online: Node = sync._online()
	sync._sign_in(online, "u1", 0)
	online._rewards_shown["title:guest"] = true
	var answers: Array = []
	online.online_events.ev_dev_answer.connect(func(op: String, error: String) -> void: answers.append([op, error, online.profile.level]))
	online._on_dev("rewards", 0)
	expect_eq(online._client.waiting("bc_dev")[0].payload, {"op": "rewards", "value": 0}, "what the server gets")
	online._client.answer("bc_dev", {"ok": true})
	expect_eq(answers, [], "not before the fresh profile")
	online._client.answer("bc_profile", {"user_id": "u1", "named": true, "visited": true, "level": 7, "new_rewards": ["title:guest"]})
	expect_eq([answers, online.profile.new_rewards], [[["rewards", "", 7]], ["title:guest"] as Array[String]], "granted anew: shown again")
	online._on_dev("chips", 5)
	online._client.answer("bc_dev", {"error": "forbidden"})
	online._client.answer("bc_profile", {"user_id": "u1", "named": true, "visited": true, "level": 7})
	expect_eq(answers.back(), ["chips", "forbidden", 7], "a refusal is told")
	online.free()


func test_gift_preview_is_local() -> void:
	var lobby := _lobby(true)
	lobby.profile.apply(_answer())
	var sent := []
	lobby.online_events.ev_dev.connect(func(op: String, _v: int) -> void: sent.append(op))
	var before: int = lobby.profile.balance
	var dev: DevDialog = lobby.dev_dialog
	lobby.dev_button.pressed.emit()
	for day in range(1, 8):
		dev.actions.get_node("Gift/B%d" % day).pressed.emit()
		var dialog: GiftDialog = lobby._gift_preview
		expect(dialog.visible and not dev.visible and dialog.gift.slot == day, "preview day %d" % day)
		expect(dialog.events != lobby.gift_dialog.events and dialog.gift != lobby.gift_dialog.gift, "isolated")
		if day == 7:
			dialog.primary_button.pressed.emit()
			expect(dialog.primary_button.disabled, "awaiting simulated claim")
			await tree.create_timer(0.45).timeout
			expect(dialog.gift.claimed and dialog.gift.amount == 40, "golden gift")
		dialog.close()
		await tree.process_frame
		expect(dev.visible, "return to dev")
	dev.actions.get_node("GiftModes/B2").pressed.emit()
	var preview: GiftDialog = lobby._gift_preview
	preview.primary_button.pressed.emit()
	await tree.create_timer(0.45).timeout
	expect_eq(preview.gift.state, ClubGift.State.RETRY, "failed claim")
	preview.primary_button.pressed.emit()
	expect_eq(preview.gift.state, ClubGift.State.READY, "retry")
	preview.primary_button.pressed.emit()
	await tree.create_timer(0.45).timeout
	expect(preview.gift.claimed, "second attempt works")
	preview.close()
	dev.actions.get_node("GiftModes/B3").pressed.emit()
	expect(lobby._gift_preview.gift.claimed, "already opened")
	lobby._gift_preview.close()
	dev.actions.get_node("GiftModes/B1").pressed.emit()
	await tree.process_frame
	await tree.process_frame
	expect(lobby._gift_preview.tilt != lobby.gift_dialog.tilt and not lobby._gift_preview.tilt.lean.is_zero_approx(), "private tilt")
	lobby.profile.apply(_answer({"dev": false}))
	expect(lobby._gift_preview == null and not dev.visible, "permission lost")
	expect(sent.is_empty() and lobby.profile.balance == before, "no commands or payment")
	await _drop(lobby)
