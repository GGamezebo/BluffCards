extends SceneTree

## First launch (Masha's welcome over the lobby) for the eye, offline, no account:
## godot --path . --script res://tests/e2e/welcome_review.gd -- --out=build/welcome --sizes=390x844,1280x800
## Shots: the smoke creeping in, the full smoke, the phone leaned both ways, a card opened, the offer; then
## the home window of a newcomer with Masha's block (`home`, `home-left/right/up` = the phone leaned,
## `home-open` = a card opened).
## `--home` = only the home window, `--web-font` = the font of a phone's browser.

func _initialize() -> void:
	_run.call_deferred()


func _arg(name: String, fallback: String) -> String:
	for part in OS.get_cmdline_user_args():
		if part.begins_with("--%s=" % name):
			return part.get_slice("=", 1)
	return fallback


func _run() -> void:
	var out := "res://" + _arg("out", "build/welcome")
	DirAccess.make_dir_recursive_absolute(out)
	if "--web-font" in OS.get_cmdline_user_args():
		var theme := load("res://src/ui/theme/noir_theme.tres") as Theme
		for look: String in ["NoirBubbleLabel", "NoirTagline"]:
			(theme.get_font("font", look) as SystemFont).font_names = PackedStringArray()
	for text in _arg("sizes", "390x844,768x1024,1280x800").split(","):
		root.size = Vector2i(int(text.get_slice("x", 0)), int(text.get_slice("x", 1)))
		await _shoot(out, text)
	quit()


func _shoot(out: String, size: String) -> void:
	var lobby: Node = load("res://src/game/scenes/lobby/lobby.tscn").instantiate()
	var profile := PlayerProfile.new()
	lobby.profile = profile
	root.add_child(lobby)
	lobby.initialize(lobby._default_data())
	profile.apply({"user_id": "u1", "name": "Р“РѕСЃС‚СЊ", "named": false})
	if not "--home" in OS.get_cmdline_user_args():
		await _shoot_welcome(lobby, out, size)
	profile.apply({"visited": true, "named": true})
	await create_timer(0.8).timeout
	await _save(out, "home", size)
	for lean: Array in [[Vector2(-1, 0), "home-left"], [Vector2(1, 0), "home-right"], [Vector2(0, 1), "home-up"]]:
		lobby._backdrop.tilt.lean = lean[0]
		await create_timer(0.1).timeout
		await _save(out, lean[1], size)
	lobby._backdrop.tilt.lean = Vector2.ZERO
	var intro: FirstIntro = lobby.home_window.intro
	print("[home] %s: Masha's line %s, cloud %s, hero %s" % [size, intro.replica.get_global_rect(), intro.action_button.get_global_rect(), lobby.home_window.hero.get_global_rect()])
	intro.backs[1].pressed.emit()
	await create_timer(1.2).timeout
	await _save(out, "home-open", size)
	lobby.deinit()
	lobby.queue_free()
	await process_frame


func _shoot_welcome(lobby: Node, out: String, size: String) -> void:
	for step: Array in [[0.5, "05"], [1.0, "15"], [1.0, "25"], [1.5, "40"], [3.0, "70"]]:
		await create_timer(step[0]).timeout
		await _save(out, step[1], size)
	for lean: Array in [[Vector2(-1, 0), "lean-left"], [Vector2(1, 0), "lean-right"], [Vector2(0, 1), "lean-up"]]:
		lobby._backdrop.tilt.lean = lean[0]
		await create_timer(0.1).timeout
		await _save(out, lean[1], size)
	lobby._backdrop.tilt.lean = Vector2.ZERO
	lobby._challenge.backs[1].pressed.emit()
	await create_timer(0.35).timeout
	await _save(out, "open", size)
	await create_timer(1.6).timeout
	await _save(out, "offer", size)
	for lean: Array in [[Vector2(-1, 0), "offer-left"], [Vector2(1, 0), "offer-right"]]:
		lobby._backdrop.tilt.lean = lean[0]
		await create_timer(0.1).timeout
		await _save(out, lean[1], size)
	lobby._backdrop.tilt.lean = Vector2.ZERO


func _save(out: String, label: String, size: String) -> void:
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("%s/%s-%s.png" % [out, label, size])
