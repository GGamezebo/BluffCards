extends SceneTree

## Offline shots of «Мой профиль» and the choice of the character → build/profile-review/.
## godot --path . --script res://tests/e2e/profile_review.gd -- --sizes=390x844,852x1846 --only=masha,avatars
const OUT := "res://build/profile-review"

var _sizes: Array[Vector2i] = [Vector2i(390, 844), Vector2i(320, 568), Vector2i(1280, 800), Vector2i(852, 1846)]
var _only: PackedStringArray = []


func _initialize() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--sizes="):
			_sizes.clear()
			for text in arg.trim_prefix("--sizes=").split(","):
				_sizes.append(Vector2i(int(text.get_slice("x", 0)), int(text.get_slice("x", 1))))
		elif arg.begins_with("--only="):
			_only = arg.trim_prefix("--only=").split(",")
	_run.call_deferred()


func _run() -> void:
	DirAccess.make_dir_recursive_absolute(OUT)
	var lobby: Node = load("res://src/game/scenes/lobby/lobby.tscn").instantiate()
	lobby.online_events = OnlineEvents.new()
	lobby.profile = PlayerProfile.new()
	root.add_child(lobby)
	lobby.initialize(lobby._default_data())
	var data := {"user_id": "me", "name": "Маша", "named": true, "visited": true, "lesson_done": true,
		"completed_games": 2, "balance": 1000, "respect": 127, "level_prestige_need": 0, "level": 12, "level_xp": 210,
		"level_xp_need": 375, "title": "sharper", "title_auto": false, "avatar": 1, "prestige": 0, "provider": "guest",
		"level_items": [{"level": 10, "kind": "title", "id": "sharper"}]}
	lobby.profile.apply(data)
	lobby.window_stack.open_stacked_window(lobby.account_window)
	await create_timer(0.5).timeout
	var states := {
		"masha": {},
		"veteran": {"level": 90, "level_xp": 1075, "level_xp_need": 1075, "level_prestige_need": 50,
			"avatar": 22, "name": "Александра Великая", "balance": 1234567},
		"guest": {"avatar": 0, "name": "Макс", "level": 1, "level_items": [], "title": "", "level_xp": 0, "level_xp_need": 100},
		"season": {"name": "Сонный Лис", "avatar": 50, "level": 100, "level_xp_need": 0,
			"club_bonus": 50, "pass": {"season": 1}, "title": "", "respect": 0},
		"cups": {"cups": {"0": 3, "500": 2, "10000": 1}, "pass": {"season": 1, "score": 12}},
		"showcase": {"level": 100, "level_xp_need": 0, "balance": 1234567, "prestige": 1625,
			"respect": 12480, "club_bonus": 50, "provider": "Google",
			"cups": {"0": 124, "100": 87, "500": 62, "2500": 39, "10000": 18, "50000": 7},
			"pass": {"season": 6, "score": 60, "owned": ["badge:1","badge:2","badge:3","badge:4","badge:5","badge:6"],
				"equipped": {"showcase": "cup:2500,cup:50000,badge:6"}}},
		"top": {"avatar": 50, "name": "Николай", "level": 100, "level_xp": 0, "level_xp_need": 0, "prestige": 64, "provider": "google", "title": ""},
	}
	for dimensions in _sizes:
		root.size = dimensions
		for state: String in states:
			if not _wanted(state):
				continue
			var shown := data.duplicate(true)
			shown.merge(states[state], true)
			lobby.profile.apply(shown)
			await _shot(state)
		lobby.profile.apply(data)
		if _wanted("tilt"):
			var art: ProfileArt = lobby.account_window.art
			art.tilt.watch(art, false)
			art.tilt = Tilt.new()
			art.tilt.leaned(Vector2.LEFT, 2.0)
			await _shot("left")
			art.tilt.leaned(Vector2.RIGHT, 2.0)
			await _shot("right")
			art.tilt.reset()
		if _wanted("avatars"):
			lobby.account_window.person_button.pressed.emit()
			await _shot("avatars")
			lobby.avatar_dialog.grid.get_child(6).pressed.emit()
			await _shot("avatars-picked")
			lobby.avatar_dialog.close()
	lobby.deinit()
	lobby.queue_free()
	await process_frame
	quit()


func _wanted(label: String) -> bool:
	return _only.is_empty() or label in _only


func _shot(label: String) -> void:
	await create_timer(0.24).timeout
	await RenderingServer.frame_post_draw
	var path := "%s/%s-%dx%d.png" % [OUT, label, root.size.x, root.size.y]
	root.get_texture().get_image().save_png(path)
