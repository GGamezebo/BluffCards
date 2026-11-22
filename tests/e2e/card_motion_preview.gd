extends SceneTree

## Offline animation capture. Run with --fixed-fps 30 for a 30 fps image sequence.
func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	for dimensions in [Vector2i(390, 844), Vector2i(1280, 800)]:
		root.size = dimensions
		var folder := "res://build/card-motion/%dx%d" % [dimensions.x, dimensions.y]
		DirAccess.make_dir_recursive_absolute(folder)
		var scene: Node = load("res://src/game/scenes/table/table.tscn").instantiate()
		root.add_child(scene)
		scene.initialize(scene._default_data())
		await create_timer(0.5).timeout
		var next: Dictionary = scene.demo_view.data.duplicate(true)
		next["hand"] = [34, 38, 43, 48]
		next["seats"][0]["cards"] = 4
		next["deal"]["last"] = 0
		next["deal"]["actor"] = 1
		for frame in 72:
			if frame == 8:
				scene.match_events.ev_view.emit(next, [{"t": "play", "seat": 0, "count": 3, "cards": [8, 17, 27], "rank": 11}, {"t": "turn", "seat": 0, "to": 1}])
			await RenderingServer.frame_post_draw
			root.get_texture().get_image().save_png(folder + "/%03d.png" % frame)
			await process_frame
		scene.deinit()
		scene.queue_free()
		await process_frame
	quit()
