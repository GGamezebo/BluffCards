extends SceneTree

## Dev tools over a tournament table, offline: the wrench, the tab «Аккаунт», the tab «Цвета» with the game's own colour
## and with a ready red → build/dev-tools/<step>-<w>x<h>.png.
## godot --path . --script res://tests/e2e/dev_tools_review.gd (`-- --sizes=390x844,1920x1080`)

const OUT := "res://build/dev-tools"

var _sizes: Array[Vector2i] = [Vector2i(390, 844), Vector2i(1920, 1080)]


class DevClient:
	extends OnlineClient

	func rpc_async(_id: String, _payload: Dictionary = {}) -> Dictionary:
		return {"dev": true}


func _initialize() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--sizes="):
			_sizes.clear()
			for item in arg.trim_prefix("--sizes=").split(","):
				_sizes.append(Vector2i(int(item.get_slice("x", 0)), int(item.get_slice("x", 1))))
	_run.call_deferred()


func _run() -> void:
	DirAccess.make_dir_recursive_absolute(OUT)
	for dimensions in _sizes:
		root.size = dimensions
		await _review(dimensions)
	quit()


func _review(dimensions: Vector2i) -> void:
	var lobby: Node = load("res://src/game/scenes/lobby/lobby.tscn").instantiate()
	var table: Node = load("res://src/game/scenes/table/table.tscn").instantiate()
	var dev: Node = load("res://src/game/scenes/dev/dev.tscn").instantiate()
	var view: Dictionary = table.demo_view.data.duplicate(true)
	view.merge({"kind": "public", "mode": "series", "fee": 2500, "deal_no": 1}, true)
	table.demo_view = TableView.new()
	table.demo_view.data = view
	dev.profile = PlayerProfile.new()
	dev.profile.signed_in = true
	dev.profile.user_id = "u"
	dev.online_events = OnlineEvents.new()
	dev.online_link = OnlineLink.new()
	dev.online_link.client = DevClient.new()
	dev.table_view = table.demo_view
	dev.get_node("DevDialog").halls.save_path = "user://dev_halls_review.cfg"
	root.add_child(lobby)
	lobby.initialize(lobby._default_data())
	lobby.profile.signed_in = true
	lobby.profile.lesson_done = true
	lobby.profile.visited = true
	lobby.profile.named = true
	lobby.profile.emit_changed()
	root.add_child(dev)
	dev.initialize({})
	await _shot("1-lobby", dimensions)
	lobby.hide()
	root.add_child(table)
	root.move_child(dev, -1)
	table.initialize(table._default_data())
	await _shot("2-table", dimensions)
	dev.open_button.pressed.emit()
	await _shot("3-account", dimensions)
	dev.dialog.halls_tab.pressed.emit()
	dev.dialog.halls.reset_button.pressed.emit()
	await _shot("4-own", dimensions)
	dev.dialog.halls.reds.get_node("Ruby").pressed.emit()
	await _shot("5-red", dimensions)
	for scene: Node in [dev, table, lobby]:
		scene.deinit()
		scene.queue_free()
	await process_frame


func _shot(step: String, dimensions: Vector2i) -> void:
	await create_timer(0.9).timeout
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("%s/%s-%dx%d.png" % [OUT, step, dimensions.x, dimensions.y])
