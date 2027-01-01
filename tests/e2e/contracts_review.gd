extends SceneTree

## «Контракты дня» offline: the row in the menu, the window in every state, the chest frame by frame, the
## strip of the result live and in the record.
## godot --path . --script res://tests/e2e/contracts_review.gd [-- --sizes=390x844,1280x800 --only=window] → build/contracts/shots/

const OUT := "res://build/contracts/shots"
var MARKS := "user://contracts_review_%d.cfg" % OS.get_process_id()
const GOALS := [["bluff5", "bluff", 5, 0, 5], ["catch3", "catch", 3, 0, 10], ["win1", "win", 1, 0, 15]]
const BIG := [["pile10", "pile", 1, 10, 10], ["bluff10", "bluff", 10, 0, 10], ["mask1", "mask", 1, 0, 15]]

var _sizes: Array[Vector2i] = [Vector2i(320, 568), Vector2i(390, 844), Vector2i(1280, 800)]
var _only: PackedStringArray = []
var _contracts: DailyContracts = load("res://src/common/contracts/daily_contracts.tres")
var _profile: PlayerProfile = load("res://src/common/player_profile.tres")


func _initialize() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--sizes="):
			_sizes.clear()
			for item in arg.trim_prefix("--sizes=").split(","):
				_sizes.append(Vector2i(int(item.get_slice("x", 0)), int(item.get_slice("x", 1))))
		elif arg.begins_with("--only="):
			_only = arg.trim_prefix("--only=").split(",")
	_run.call_deferred()


func _run() -> void:
	DirAccess.make_dir_recursive_absolute(OUT)
	_profile.signed_in = true
	_profile.named = true
	_profile.visited = true
	_profile.lesson_done = true
	_profile.completed_games = 9
	_profile.user_id = "review"
	for dimensions in _sizes:
		root.size = dimensions
		if _wants("menu"):
			await _menu(dimensions)
		if _wants("window"):
			await _window(dimensions)
		for players in [4, 6]:
			if _wants("result"):
				await _result(players, dimensions)
	DirAccess.remove_absolute(ProjectSettings.globalize_path(MARKS))
	quit()


func _wants(part: String) -> bool:
	return _only.is_empty() or part in _only


func _day(have: Array, chest: String, goals: Array = GOALS) -> void:
	_contracts.reset()
	var list := []
	for i in goals.size():
		var g: Array = goals[i]
		list.append({"id": g[0], "kind": g[1], "need": g[2], "min": g[3], "coins": g[4], "have": have[i]})
	_contracts.apply({"day": "2026-12-27", "rev": 1, "now": 0, "ends": 31336000, "goals": list, "chest": {"coins": 10, "state": chest}})


func _menu(dimensions: Vector2i) -> void:
	for state: Array in [["menu-lesson", [0, 0, 0], "closed"], ["menu", [5, 2, 0], "closed"], ["menu-ready", [5, 3, 1], "ready"], ["menu-claimed", [5, 3, 1], "claimed"]]:
		_day(state[1], state[2])
		_profile.lesson_done = state[0] != "menu-lesson" # a newcomer who has not played the lesson yet
		_profile.completed_games = 9 if _profile.lesson_done else 0
		var scene: Node = load("res://src/game/scenes/lobby/lobby.tscn").instantiate()
		root.add_child(scene)
		if scene.get("marks_path") != null:
			scene.marks_path = MARKS
		scene.initialize(scene._default_data())
		await create_timer(0.85).timeout
		await _shot(state[0], dimensions)
		if state[0] == "menu":
			_contracts.reset() # the same menu before the server answers
			scene.home_window.set_status("Подключение…")
			await _shot("menu-waiting", dimensions)
			scene.home_window.set_status("")
			_day(state[1], state[2])
			(load("res://src/common/notices/notices.tres") as Notices).push("Партия идёт без вас. Результат появится в «Играх»", "games")
			await create_timer(0.12).timeout
			await _shot("news-0", dimensions)
			await create_timer(0.6).timeout
			await _shot("news", dimensions)
		await _drop(scene)


func _window(dimensions: Vector2i) -> void:
	DirAccess.remove_absolute(ProjectSettings.globalize_path(MARKS))
	_day([0, 0, 0], "closed")
	var scene := _open({"from": "lobby"})
	for at: Array in [["seal-0", 0.3], ["seal-1", 0.36], ["seal-2", 0.1], ["0of3", 1.0]]:
		await create_timer(at[1]).timeout
		await _shot("window-" + at[0], dimensions)
	await _drop(scene)
	_day([5, 2, 0], "closed")
	scene = _open({"from": "lobby"})
	await create_timer(0.7).timeout
	await _shot("window-1of3", dimensions)
	_day([5, 3, 0], "closed")
	await create_timer(0.8).timeout
	await _shot("window-2of3", dimensions)
	_day([5, 2, 0], "closed")
	await create_timer(0.8).timeout
	var before: Rect2 = scene.main_button.get_global_rect()
	scene.tickets[1].pressed.emit()
	await create_timer(0.15).timeout
	assert(scene.main_button.get_global_rect().is_equal_approx(before))
	await _shot("window-hint", dimensions)
	scene.chest.pressed.emit()
	await create_timer(0.4).timeout
	await _shot("window-locked", dimensions)
	await _drop(scene)
	_day([5, 3, 1], "ready")
	scene = _open({"from": "result"})
	await create_timer(0.8).timeout
	await _shot("window-ready", dimensions)
	scene.main_button.pressed.emit()
	_contracts.chest = "claimed"
	_contracts.emit_changed()
	_profile.balance += 10
	_profile.emit_changed()
	scene.online_events.ev_contracts_claimed.emit(10)
	for at: Array in [["open-0", 0.2], ["open-1", 0.25], ["open-2", 0.25], ["open-3", 0.3], ["claimed", 1.6]]:
		await create_timer(at[1]).timeout
		await _shot("window-" + at[0], dimensions)
	await _drop(scene)
	_day([1, 7, 0], "closed", BIG)
	scene = _open({"from": "lobby"})
	await create_timer(0.7).timeout
	await _shot("window-big", dimensions)
	await _drop(scene)


func _open(data: Dictionary) -> Node:
	var scene: Node = load("res://src/game/scenes/contracts/contracts.tscn").instantiate()
	scene.marks_path = MARKS
	root.add_child(scene)
	scene.initialize(data)
	return scene


func _result(players: int, dimensions: Vector2i) -> void:
	_day([5, 2, 0], "closed")
	var live: Dictionary = load("res://tests/e2e/ui_layout_preview.gd").table_with_seats((load("res://src/game/scenes/result/demo_view.tres") as TableView).data, players)
	var order: Array = [1, 0] + range(2, players)
	var prizes := {}
	for i in players:
		prizes[str(order[i])] = [36, 23, 15, 7, 5, 5][i]
	var steps := [{"id": "bluff5", "kind": "bluff", "need": 5, "min": 0, "coins": 5, "before": 2, "after": 5},
		{"id": "catch3", "kind": "catch", "need": 3, "min": 0, "coins": 10, "before": 1, "after": 2},
		{"id": "win1", "kind": "win", "need": 1, "min": 0, "coins": 15, "before": 0, "after": 0}]
	live["game"] = "g%d%s" % [players, dimensions]
	live["result"].merge({"placements": order.map(func(s: int) -> Array: return [s]), "place": 2, "prizes": prizes, "coins": 23, "final": true,
		"awards": {"0": [{"id": "lens", "count": 3, "coins": 3}, {"id": "mask", "count": 1, "coins": 2}, {"id": "series", "count": 1, "coins": 3}], "1": [{"id": "shield", "count": 1, "coins": 5}, {"id": "lens", "count": 1, "coins": 1}], "3": [{"id": "lens", "count": 1, "coins": 2}]},
		"standings": order.map(func(s: int) -> Dictionary: return {"seat": s, "minus": s + 1}), "contracts": {"day": "2026-12-27", "steps": steps}}, true)
	DirAccess.remove_absolute(ProjectSettings.globalize_path(MARKS))
	var scene: Node = load("res://src/game/scenes/result/result.tscn").instantiate()
	scene.marks_path = MARKS
	scene.demo_view = TableView.new()
	scene.demo_view.data = live
	root.add_child(scene)
	scene.initialize(scene._default_data())
	await create_timer(0.8).timeout
	var height: float = scene.contract_strip.size.y
	await _shot("result-%d-a" % players, dimensions)
	await create_timer(0.62).timeout
	await _shot("result-%d-b" % players, dimensions)
	await create_timer(1.7).timeout
	assert(scene.contract_strip.size.y == height)
	await _shot("result-%d" % players, dimensions)
	# A player's row opens and shuts.
	var row: ResultRow = scene.places_box.get_child(0)
	row.toggle.pressed.emit()
	for at: Array in [["row-0", 0.08], ["row-1", 0.08], ["row-open", 0.5]]:
		await create_timer(at[1]).timeout
		await _shot("%s-%d" % [at[0], players], dimensions)
	row.toggle.pressed.emit()
	await create_timer(0.1).timeout
	await _shot("row-shut-%d" % players, dimensions)
	await _drop(scene)
	var record := {"id": "r", "kind": "public", "mode": "quick", "size": players, "fee": 0, "state": "done", "seen": true, "started": 1798300000000, "ended": 1798300000000,
		"place": 2, "coins": 23, "extra": {"personalStats": live["result"].get("personalStats"), "contracts": live["result"]["contracts"]},
		"players": order.map(func(s: int) -> Dictionary: return {"name": live["seats"][s]["name"], "avatar": live["seats"][s].get("avatar", 0), "place": order.find(s) + 1, "minus": s + 1, "me": s == 0, "coins": prizes[str(s)], "seat": s})}
	scene = load("res://src/game/scenes/result/result.tscn").instantiate()
	root.add_child(scene)
	scene.initialize({"record": record})
	await create_timer(0.8).timeout
	await _shot("record-%d" % players, dimensions)
	await _drop(scene)


func _drop(scene: Node) -> void:
	scene.deinit()
	scene.queue_free()
	await process_frame


func _shot(label: String, dimensions: Vector2i) -> void:
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("%s/%s-%dx%d.png" % [OUT, label, dimensions.x, dimensions.y])
