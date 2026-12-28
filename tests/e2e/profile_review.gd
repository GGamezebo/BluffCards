extends SceneTree

## Offline profile shots. godot --path . --script res://tests/e2e/profile_review.gd
const OUT := "res://build/profile-review"


func _initialize() -> void:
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
		"level_xp_need": 375, "title": "sharper", "title_auto": false, "avatar": 1,
		"level_items": [{"level": 10, "kind": "title", "id": "sharper"}]}
	lobby.profile.apply(data)
	lobby.window_stack.open_stacked_window(lobby.account_window)
	await create_timer(0.5).timeout
	for dimensions: Vector2i in [Vector2i(390, 844), Vector2i(320, 568), Vector2i(1280, 800)]:
		root.size = dimensions
		lobby.profile.apply(data)
		await _shot("masha")
		if dimensions.x == 390:
			var art: ProfileArt = lobby.account_window.art
			art.tilt.watch(art, false)
			art.tilt = Tilt.new()
			art.tilt.leaned(Vector2.LEFT, 2.0)
			await _shot("left")
			art.tilt.leaned(Vector2.RIGHT, 2.0)
			await _shot("right")
			art.tilt.reset()
		var veteran := data.duplicate(true)
		veteran.merge({"level": 90, "level_xp": 1075, "level_xp_need": 1075, "level_prestige_need": 50,
			"avatar": 22, "name": "Александра Великая", "balance": 1234567}, true)
		lobby.profile.apply(veteran)
		await _shot("veteran")
		var guest := data.duplicate(true)
		guest.merge({"avatar": 0, "name": "Макс", "level": 1, "level_items": [], "title": "", "level_xp": 0, "level_xp_need": 100}, true)
		lobby.profile.apply(guest)
		await _shot("guest")
	lobby.deinit()
	lobby.queue_free()
	await process_frame
	quit()


func _shot(label: String) -> void:
	await create_timer(0.24).timeout
	await RenderingServer.frame_post_draw
	var path := "%s/%s-%dx%d.png" % [OUT, label, root.size.x, root.size.y]
	root.get_texture().get_image().save_png(path)
