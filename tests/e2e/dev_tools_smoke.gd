extends "res://tests/e2e/play_smoke.gd"

## Live dev window against a LOCAL server with BC_DEV=1: real presses of its buttons, the profile after each.
## godot --path . --script res://tests/e2e/dev_tools_smoke.gd -- --profile=dev --shots=<dir>
## Set BLUFF_NAKAMA_HOST=127.0.0.1 first: online_local.tres points to the test host.

var _profile: PlayerProfile = load("res://src/common/player_profile.tres")
var _contracts: DailyContracts = load("res://src/common/contracts/daily_contracts.tres")
var _lobby: Node
var _bad := 0


func _run() -> void:
	_started_ms = Time.get_ticks_msec()
	DisplayServer.window_set_size(Vector2i(390, 844))
	_main = (load("res://main.tscn") as PackedScene).instantiate()
	root.add_child(_main)
	current_scene = _main
	_lobby = await _wait_scene("Lobby")
	await _wait(func() -> bool: return _profile.signed_in and _contracts.is_ready(), "sign in")
	_lobby.online_events.ev_mark_visited.emit()
	_lobby.online_events.ev_lesson_done.emit()
	_profile.emit_changed()
	await _frames(40)
	if _lobby.name_dialog.visible:
		_lobby.name_dialog.close_button.pressed.emit()
	_check(_lobby.dev_button.visible, "the wrench beside the gear")
	await _frames(20)
	_shot("menu")
	await _press("LevelTo/B1")
	await _press("Rewards")
	var chips := _profile.balance
	await _press("Chips/B1")
	_check(_profile.balance == chips + 1000, "chips +1000")
	await _press("Level/B2")
	_check(_profile.level == 2 and _lobby.reward_show.is_open(), "level 2 with its window")
	await create_timer(2.0).timeout
	_shot("level")
	_lobby.reward_show.window.later.pressed.emit()
	await create_timer(1.0).timeout
	await _press("Xp/B3")
	_check(_profile.level == 2 and _profile.level_xp == _profile.level_xp_need - 1, "one point short of level 3")
	await _press("Prestige/B1")
	_check(_profile.prestige >= 10, "prestige")
	await _press("Contracts/B2")
	_check(_contracts.chest == "closed", "new contracts")
	await _press("Contracts/B1")
	await _wait(func() -> bool: return _contracts.chest == "ready", "the chest")
	await _press("Contracts/B3")
	await _wait(func() -> bool: return _contracts.chest == "closed" and _contracts.goals.all(func(g: Dictionary) -> bool: return int(g["have"]) == 0), "contracts from zero")
	await _press("Games/B1")
	_check(_profile.completed_games == 1, "one first game")
	await _press("Games/B2")
	_check(_profile.completed_games == 2 and _profile.lesson_done, "both first games skipped, the onboarding is over")
	_check(_lobby.home_window.plaque.visible, "the daily contracts are in the menu")
	_lobby.dev_dialog.scroll.scroll_vertical = 9999
	await _frames(5)
	_shot("dialog")
	await _press("Chips/B3")
	_check(_profile.balance == 0, "chips to zero")
	_main.queue_free()
	await create_timer(1.0).timeout
	print("[e2e] OK" if _bad == 0 else "[e2e] FAIL")
	quit(0 if _bad == 0 else 1)


func _press(path: String) -> void:
	var dialog: DevDialog = _lobby.dev_dialog
	if not dialog.visible:
		_lobby.dev_button.pressed.emit()
		await _frames(20)
	var answered := [false]
	_lobby.online_events.ev_dev_answer.connect(func(_op: String, error: String) -> void:
		answered[0] = true
		_check(error.is_empty(), "%s %s" % [path, error]), CONNECT_ONE_SHOT)
	(dialog.actions.get_node(path if "/" in path else "Player/B1") as Button).pressed.emit()
	await _wait(func() -> bool: return answered[0], path)
	await _frames(5)
	if path != "Level/B2" and _lobby.reward_show.is_open():
		_lobby.reward_show.close()
		await create_timer(0.5).timeout


func _check(good: bool, what: String) -> void:
	print("[dev] ", "ok  " if good else "BAD ", what)
	if not good:
		_bad += 1
