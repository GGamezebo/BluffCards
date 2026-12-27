extends SceneTree

## «Бонусы мастерства» offline: the table's flash frame by frame, the result and the record from «Игры».
## godot --path . --script res://tests/e2e/awards_review.gd [-- --sizes=390x844,1280x800] → build/awards/

const TABLE_AT: Array[float] = [0.12, 0.35, 0.62, 0.85, 1.4]
var _sizes: Array[Vector2i] = [Vector2i(390, 844), Vector2i(1280, 800)]


func _initialize() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--sizes="):
			_sizes.clear()
			for item in arg.trim_prefix("--sizes=").split(","):
				_sizes.append(Vector2i(int(item.get_slice("x", 0)), int(item.get_slice("x", 1))))
	_run.call_deferred()


func _run() -> void:
	DirAccess.make_dir_recursive_absolute("res://build/awards")
	for dimensions in _sizes:
		root.size = dimensions
		for players in [4, 6]:
			await _table(players, dimensions)
			await _result(players, dimensions)
	quit()


static func seats_of(demo: Dictionary, count: int) -> Dictionary:
	return load("res://tests/e2e/ui_layout_preview.gd").table_with_seats(demo, count)


func _table(players: int, dimensions: Vector2i) -> void:
	var scene: Node = load("res://src/game/scenes/table/table.tscn").instantiate()
	scene.demo_view = TableView.new()
	scene.demo_view.data = seats_of((load("res://src/game/scenes/table/demo_view.tres") as TableView).data, players)
	root.add_child(scene)
	scene.initialize(scene._default_data())
	await create_timer(0.8).timeout
	var kinds := [["mask", 2]] if players == 4 else [["series", 3], ["fan", 3], ["lens", 1]]
	var view: Dictionary = scene.demo_view.data.duplicate(true)
	view["bonus"] = 4 if players == 4 else 10
	scene._view.data["bonus"] = view["bonus"]
	scene._show_award({"no": 1, "awards": kinds.map(func(k: Array) -> Dictionary: return {"id": k[0], "count": 1, "coins": k[1]})})
	var at := 0.0
	for moment in TABLE_AT:
		await create_timer(moment - at).timeout
		at = moment
		await _shot("table-%d-%.2f" % [players, moment], dimensions)
	scene.deinit()
	scene.queue_free()
	await process_frame


func _result(players: int, dimensions: Vector2i) -> void:
	var live := seats_of((load("res://src/game/scenes/result/demo_view.tres") as TableView).data, players)
	var order: Array = range(players)
	var awards := {
		"0": [["lens", 3, 3], ["mask", 1, 2], ["fan", 1, 3]], "1": [["shield", 1, 5], ["lens", 1, 1]],
		"2": [["series", 1, 3], ["fan", 1, 3], ["mask", 1, 2], ["nerves", 1, 2]], "3": [["lens", 2, 2]],
		"4": [["lens", 1, 1], ["mask", 1, 2], ["nerves", 1, 2], ["fan", 1, 3], ["shield", 1, 2]], "5": [["nerves", 1, 2]],
	}
	var prizes := {}
	var given := {}
	var places: Array = [40, 20, 10, 5, 5, 5] if players == 6 else [30, 15, 5, 5]
	order = [1, 0, 2, 3] + range(4, players)
	for i in players:
		var seat: int = order[i]
		var items: Array = awards[str(seat)].map(func(a: Array) -> Dictionary: return {"id": a[0], "count": a[1], "coins": a[2]})
		given[str(seat)] = items
		prizes[str(seat)] = int(places[i]) + items.reduce(func(sum: int, a: Dictionary) -> int: return sum + int(a["coins"]), 0)
	live["result"].merge({"placements": order.map(func(s: int) -> Array: return [s]), "place": 2, "prizes": prizes, "awards": given,
		"coins": prizes["0"], "final": true, "standings": order.map(func(s: int) -> Dictionary: return {"seat": s, "minus": s + 1})}, true)
	var record := {"id": "r", "kind": "public", "mode": "quick", "size": players, "fee": 0, "state": "done", "seen": true,
		"started": 1798300000000, "ended": 1798300000000, "place": 2, "coins": prizes["0"], "extra": {"moment": live["result"].get("moment"), "personalStats": live["result"].get("personalStats")},
		"players": order.map(func(s: int) -> Dictionary: return {"name": live["seats"][s]["name"], "avatar": live["seats"][s].get("avatar", 0), "place": order.find(s) + 1,
			"minus": s + 1, "me": s == 0, "coins": prizes[str(s)], "seat": s, "awards": given[str(s)]})}
	for kind in ["result", "record"]:
		var scene: Node = load("res://src/game/scenes/result/result.tscn").instantiate()
		if kind == "result":
			scene.demo_view = TableView.new()
			scene.demo_view.data = live
		root.add_child(scene)
		scene.initialize(scene._default_data() if kind == "result" else {"record": record})
		await create_timer(1.65).timeout
		await _shot("%s-%d" % [kind, players], dimensions)
		var scroll := scene.get_node("Column/Frame/Paper/Scroll") as ScrollContainer
		(scene.personal_awards.badges.get_child(0) as Button).pressed.emit()
		var before: Vector2 = scene.places_box.global_position
		await process_frame
		await process_frame
		assert(scene.places_box.global_position.is_equal_approx(before))
		scroll.scroll_vertical = 100000
		await create_timer(0.8).timeout
		await _shot("%s-%d-end" % [kind, players], dimensions)
		scene.deinit()
		scene.queue_free()
		await process_frame


func _shot(label: String, dimensions: Vector2i) -> void:
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("res://build/awards/%s-%dx%d.png" % [label, dimensions.x, dimensions.y])
