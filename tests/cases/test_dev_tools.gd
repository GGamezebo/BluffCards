extends TestCase

## Dev tools: a state of their own that the rest of the game does not know; the wrench needs the server's flag; one
## command at a time, a higher level brings «Новый уровень»; previews touch no server; the colours of the halls change
## on the open table and go back.

const Sync = preload("res://tests/cases/test_history_sync.gd")
const DIR := "res://src/game/scenes/dev"
const HALLS_PATH := "user://test_dev_halls.cfg"


func _dev() -> Node:
	var viewport := SubViewport.new()
	viewport.size = Vector2i(720, 1558)
	tree.root.add_child(viewport)
	var dev: Node = load(DIR + "/dev.tscn").instantiate()
	dev.online_events = OnlineEvents.new()
	dev.profile = PlayerProfile.new()
	dev.online_link = OnlineLink.new()
	dev.online_link.client = Sync.FakeClient.new()
	dev.table_view = TableView.new()
	dev.get_node("DevDialog").halls.palette = dev.get_node("DevDialog").halls.palette.duplicate(true)
	dev.get_node("DevDialog").halls.save_path = HALLS_PATH
	if FileAccess.file_exists(HALLS_PATH):
		DirAccess.remove_absolute(HALLS_PATH)
	viewport.add_child(dev)
	dev.initialize({})
	return dev


func _drop(dev: Node) -> void:
	dev.deinit()
	dev.get_parent().queue_free()
	await tree.process_frame


func _answer(extra: Dictionary = {}) -> Dictionary:
	var data := {"user_id": "u", "named": true, "visited": true, "lesson_done": true, "level": 3, "dev": true}
	data.merge(extra, true)
	return data


## The player signs in, the dev tools ask the server for its flag.
func _sign_in(dev: Node, answer: Dictionary) -> void:
	dev.profile.signed_in = true
	dev.profile.apply(_answer())
	dev.online_link.client.answer("bc_profile", answer)


func _files(dir_path: String) -> Array[String]:
	var out: Array[String] = []
	for sub in DirAccess.get_directories_at(dir_path):
		out.append_array(_files(dir_path.path_join(sub)))
	for file in DirAccess.get_files_at(dir_path):
		if file.get_extension() in ["gd", "tscn", "tres"]:
			out.append(dir_path.path_join(file))
	return out


func test_the_game_does_not_know_them() -> void:
	var wiring := {"res://src/game/main.gd": "DevContext", "res://src/game/hfsm/hfsm_scene_paths.gd": "scenes/dev/"}
	var trace := RegEx.create_from_string("scenes/dev/|\\bDev[A-Z]\\w+|\\bbc_dev\\b|\\bev_dev|\\bdev_(tools|build|button|dialog)\\b|has_feature\\(\"dev\"\\)")
	for path in _files("res://src") + _files("res://core"):
		if path.begins_with(DIR + "/"):
			continue
		for found in trace.search_all(FileAccess.get_file_as_string(path)):
			expect(wiring.get(path, "") == found.get_string(), "%s knows of the dev tools: %s" % [path, found.get_string()])


func test_a_state_of_their_own() -> void:
	var app: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://src/game/hfsm/app_hfsm.json"))["App"]
	expect_eq(app["states"].keys().back(), "Dev", "the last one: over every screen")
	var host := Node.new()
	tree.root.add_child(host)
	var hfsm := HFSM.new(HfsmLoader.load_tree({"App": {"states": {"Dev": app["states"]["Dev"]}}}), {"context": {"DevContext": DevContext}},
		{"host": host, "paths": {"dev": DIR + "/dev.tscn"}})
	var dev := hfsm.get_mounted_scene("DevTools")
	expect(dev != null and not dev.open_button.visible, "a debug build mounts them, hidden before the server speaks")
	hfsm.clear()
	host.queue_free()
	await tree.process_frame


func test_the_flag_of_the_server_is_needed() -> void:
	var dev := _dev()
	_sign_in(dev, _answer({"dev": false}))
	expect(not dev.open_button.visible, "a server without the flag")
	dev.profile.apply(_answer())
	expect_eq(dev.online_link.client.waiting("bc_profile").size(), 0, "asked once per account")
	await _drop(dev)
	dev = _dev()
	_sign_in(dev, {"error": "offline"})
	expect(not dev.open_button.visible, "no answer")
	_sign_in(dev, _answer())
	expect(dev.open_button.visible, "asked again after a lost answer")
	dev.open_button.pressed.emit()
	expect(dev.dialog.visible, "it opens")
	dev.profile.signed_in = false
	dev.profile.emit_changed()
	expect(not dev.open_button.visible and not dev.dialog.visible, "signed out: gone with its window")
	await _drop(dev)


func test_one_command_at_a_time_and_a_new_level() -> void:
	var dev := _dev()
	var client: Sync.FakeClient = dev.online_link.client
	var seen: Array = []
	dev.online_events.ev_rewards_seen.connect(func(keys: Array[String]) -> void: seen.append_array(keys))
	_sign_in(dev, _answer())
	dev.open_button.pressed.emit()
	var dialog: DevDialog = dev.dialog
	expect(dialog._buttons.size() >= 15 and dialog._buttons.all(func(b: DevAction) -> bool: return not b.op.is_empty()), "every button has its command")
	for frame in 3:
		await tree.process_frame
	expect_eq(swipe_blockers(dialog.scroll), [] as Array[String], "a finger scrolls over the buttons")
	dialog.actions.get_node("Chips/B1").pressed.emit()
	expect_eq(client.waiting("bc_dev")[0].payload, {"op": "chips", "value": 1000}, "the command goes out")
	client.answer("bc_dev", {"ok": true})
	expect(dialog._buttons.all(func(b: DevAction) -> bool: return b.disabled), "locked until the fresh profile")
	client.answer("bc_profile", _answer({"balance": 2000}))
	expect(dialog.visible and not dialog._buttons[0].disabled, "ready for the next one")
	expect("2 000" in dialog.state_label.text.replace(" ", " "), "the new balance: " + dialog.state_label.text)
	dialog.actions.get_node("Level/B2").pressed.emit()
	client.answer("bc_dev", {"error": "busy"})
	client.answer("bc_profile", _answer({"balance": 2000}))
	expect(dialog.visible and not dialog._buttons[0].disabled and not dev.reward_show.is_open(), "a refusal changes nothing")
	dialog.actions.get_node("Level/B2").pressed.emit()
	client.answer("bc_dev", {"ok": true})
	client.answer("bc_profile", _answer({"level": 4, "new_rewards": ["title:guest"]}))
	expect(not dialog.visible and dev.reward_show.is_open(), "a higher level is celebrated")
	expect_eq(dev.reward_show.window.number.text, "4", "with its number")
	expect_eq(seen, ["title:guest"], "the lobby offers the same ones no more")
	await _drop(dev)


func test_previews_are_local() -> void:
	var dev := _dev()
	_sign_in(dev, _answer())
	var before: int = dev.profile.balance
	var dialog: DevDialog = dev.dialog
	dev.open_button.pressed.emit()
	for day in range(1, 8):
		dialog.actions.get_node("Gift/B%d" % day).pressed.emit()
		var gift: GiftDialog = dev._gift
		expect(gift.visible and not dialog.visible and gift.gift.slot == day, "preview day %d" % day)
		expect(gift.events != dev.online_events and gift.gift != dev.club_gift, "isolated")
		if day == 7:
			gift.primary_button.pressed.emit()
			expect(gift.primary_button.disabled, "awaiting simulated claim")
			await tree.create_timer(0.45).timeout
			expect(gift.gift.claimed and gift.gift.amount == 40, "golden gift")
		gift.close()
		await tree.process_frame
		expect(dialog.visible, "return to dev")
	dialog.actions.get_node("GiftModes/B2").pressed.emit()
	var preview: GiftDialog = dev._gift
	preview.primary_button.pressed.emit()
	await tree.create_timer(0.45).timeout
	expect_eq(preview.gift.state, ClubGift.State.RETRY, "failed claim")
	preview.primary_button.pressed.emit()
	expect_eq(preview.gift.state, ClubGift.State.READY, "retry")
	preview.primary_button.pressed.emit()
	await tree.create_timer(0.45).timeout
	expect(preview.gift.claimed, "second attempt works")
	preview.close()
	dialog.actions.get_node("GiftModes/B3").pressed.emit()
	expect(dev._gift.gift.claimed, "already opened")
	dev._gift.close()
	var marked: Array = []
	dev.season.ev_seen.connect(func(_user: String, number: int) -> void: marked.append(number))
	dialog.actions.get_node("Season/Top5").pressed.emit()
	expect(dev.season.visible and not dialog.visible and "5%" in dev.season.summary.text, "the envelope of a tier")
	dev.season.primary_button.pressed.emit()
	expect_eq(dev.season.hint.text, "Предпросмотр Dev", "says it is not real")
	dev.season.close()
	expect_eq(marked, [], "no season is marked as seen")
	dev.open_button.pressed.emit()
	dialog.actions.get_node("GiftModes/B1").pressed.emit()
	await tree.process_frame
	await tree.process_frame
	var shared: Tilt = load("res://src/common/tilt.tres")
	expect(dev._gift.tilt != shared and not dev._gift.tilt.lean.is_zero_approx(), "private tilt")
	dev.profile.signed_in = false
	dev.profile.emit_changed()
	expect(dev._gift == null and not dialog.visible, "permission lost")
	expect(dev.online_link.client.calls.is_empty() and dev.profile.balance == before, "no commands or payment")
	await _drop(dev)


func test_colours_of_the_halls() -> void:
	var dev := _dev()
	var halls: DevHalls = dev.dialog.halls
	var palette := halls.palette
	var own := palette.cloths.duplicate()
	var room: ClubRoom = load("res://src/game/scenes/table/club_room.tscn").instantiate()
	room.halls = palette
	dev.get_parent().add_child(room)
	room.dress(2)
	_sign_in(dev, _answer({"fees": [100, 500, 2500, 10000, 50000]}))
	dev.profile.fees.assign([100, 500, 2500, 10000, 50000])
	dev.table_view.data = {"kind": "public", "mode": "series", "fee": 2500}
	dev.open_button.pressed.emit()
	dev.dialog.halls_tab.pressed.emit()
	expect(halls.visible and not dev.dialog.scroll.visible and not dev.dialog.dim.visible, "its own tab, the table stays in sight")
	expect_eq(halls._hall, 2, "the hall on screen is chosen")
	halls.reds.get_node("Ruby").pressed.emit()
	expect_eq([room.felt.modulate, room.night.modulate], [halls.red_cloth, halls.red_air], "the open table is red at once")
	halls.hue.value = 10.0
	expect(room.felt.modulate != halls.red_cloth and palette.cloths[2] == room.felt.modulate, "the slider shifts it")
	expect_eq([palette.cloths[1], palette.cloths[3]], [own[1], own[3]], "the other halls stay")
	halls._save()
	var chosen := palette.cloths[2]
	halls.stop()
	expect_eq(palette.cloths, own, "stopped: the colours of the game")
	halls.start()
	expect_eq(palette.cloths[2], chosen, "the choice stays on the device")
	halls.reset_button.pressed.emit()
	expect_eq([palette.cloths, room.felt.modulate, halls.hue.value], [own, own[2], 0.0], "back to the colour of the game")
	dev.dialog.account_tab.pressed.emit()
	expect(dev.dialog.scroll.visible and dev.dialog.dim.visible and not halls.visible, "back to the account")
	await _drop(dev)
