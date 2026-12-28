extends "res://tests/e2e/dev_tools_smoke.gd"

## New local QA account only. Re-run with the same profile to check persistence.
func _run() -> void:
	_started_ms = Time.get_ticks_msec()
	var config := OnlineConfig.new()
	config.load_overrides()
	if config.address() != "127.0.0.1:7360" or config.use_ssl or not config.profile.begins_with("qa"):
		quit(1)
		return
	DisplayServer.window_set_size(Vector2i(390, 844))
	_main = (load("res://main.tscn") as PackedScene).instantiate()
	root.add_child(_main)
	current_scene = _main
	_lobby = await _wait_scene("Lobby")
	var dialog: GiftDialog = _lobby.gift_dialog
	var gift := dialog.gift
	await _wait(func() -> bool: return _profile.signed_in and gift.available(), "gift")
	# Let the lobby's initial profile refresh finish before simulating the lesson.
	await create_timer(1.0).timeout
	if not _profile.lesson_done:
		_lobby.online_events.ev_mark_visited.emit()
		_lobby.online_events.ev_lesson_done.emit()
		_profile.emit_changed()
	await create_timer(0.5).timeout
	_lobby.online_events.ev_refresh_profile.emit()
	await _wait(func() -> bool: return _profile.lesson_done, "lesson")
	await create_timer(1.0).timeout
	if _lobby.name_dialog.visible:
		_lobby.name_dialog.close()
	await _frames(10)
	_check(_lobby.home_window.gift_button.is_visible_in_tree(), "entry")
	_lobby.home_window.gift_button.pressed.emit()
	await _wait(func() -> bool: return dialog.visible and not dialog.primary_button.disabled, "dialog")
	var before := _profile.balance
	var delta := 0 if gift.claimed else gift.amount
	if not gift.claimed:
		dialog.primary_button.pressed.emit()
		dialog.close()
		await _wait(func() -> bool: return gift.claimed, "paid while closed")
		_check(not dialog.visible and not dialog.coin.visible, "silent completion")
		_lobby.home_window.gift_button.pressed.emit()
		await _wait(func() -> bool: return dialog.visible and gift.state == ClubGift.State.CLAIMED, "reopen")
	_check(_profile.balance == before + delta, "wallet")
	_check(gift.total == 1, "single claim")
	dialog.primary_button.pressed.emit()
	_check(not dialog.visible, "closed")
	quit(1 if _bad else 0)
