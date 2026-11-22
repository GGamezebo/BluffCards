extends SceneTree

## Offline visual review: godot --path . --script res://tests/e2e/ui_layout_preview.gd
## Screenshots go to build/ui-layout; no server or account is needed.
func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	DirAccess.make_dir_recursive_absolute("res://build/ui-layout")
	for dimensions in [Vector2i(390, 844), Vector2i(768, 1024), Vector2i(1280, 800), Vector2i(1920, 1080)]:
		root.size = dimensions
		for kind in ["lobby", "table"]:
			var scene: Node = load("res://src/game/scenes/%s/%s.tscn" % [kind, kind]).instantiate()
			root.add_child(scene)
			scene.initialize(scene._default_data())
			await create_timer(0.6).timeout
			await RenderingServer.frame_post_draw
			root.get_texture().get_image().save_png("res://build/ui-layout/%s-%dx%d.png" % [kind, dimensions.x, dimensions.y])
			if kind == "table":
				var view: Dictionary = scene.demo_view.data.duplicate(true)
				view["hand"] = range(39)
				while view["seats"].size() < 10:
					var seat: Dictionary = view["seats"][1].duplicate(true)
					seat["seat"] = view["seats"].size()
					seat["name"] = "Игрок %d" % (view["seats"].size() + 1)
					view["seats"].append(seat)
				scene.match_events.ev_view.emit(view, [])
				await create_timer(0.3).timeout
				await RenderingServer.frame_post_draw
				root.get_texture().get_image().save_png("res://build/ui-layout/table-full-%dx%d.png" % [dimensions.x, dimensions.y])
			scene.deinit()
			scene.queue_free()
			await process_frame
	quit()
