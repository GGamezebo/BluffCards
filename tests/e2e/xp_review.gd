extends SceneTree

## Experience of a finished game offline: the own card of the result frame by frame while a new level comes,
## the cloud, late numbers, no prestige, the last level, shared win, cup, friends, the record, the account.
## godot --path . --script res://tests/e2e/xp_review.gd [-- --sizes=390x844,1280x800 --only=up,record] → build/xp-review/

const OUT := "res://build/xp-review"
var MARKS := "user://xp_review_%d.cfg" % OS.get_process_id()

var _sizes: Array[Vector2i] = [Vector2i(320, 568), Vector2i(390, 844), Vector2i(1280, 800)]
var _only: PackedStringArray = []
var _profile: PlayerProfile = load("res://src/common/player_profile.tres")
var _bad: int = 0


func _initialize() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--sizes="):
			_sizes.clear()
			for item in arg.trim_prefix("--sizes=").split(","):
				_sizes.append(Vector2i(int(item.get_slice("x", 0)), int(item.get_slice("x", 1))))
		elif arg.begins_with("--only="):
			_only = arg.trim_prefix("--only=").split(",")
	_run.call_deferred()


static func point(level: int, xp: int, need: int, prestige_need: int = 0, prestige: int = 0) -> Dictionary:
	return {"level": level, "xp": xp, "xpNeed": need, "prestigeNeed": prestige_need, "prestige": prestige}


static func shot(before: Dictionary, after: Dictionary, parts: Array = [["finish", 30], ["place", 20, 2], ["caught", 15, 3]], prestige: int = 0) -> Dictionary:
	var sum := 0
	var list := []
	for p: Array in parts:
		sum += p[1]
		var part := {"id": p[0], "xp": p[1]}
		if p.size() > 2:
			part["place" if p[0] == "place" else "count"] = p[2]
		list.append(part)
	return {"v": 1, "xp": sum, "prestige": prestige, "parts": list, "before": before, "after": after, "max": after["xpNeed"] == 0}


func _view(players: int, place: int, progress: Variant, extra: Dictionary = {}) -> Dictionary:
	var live: Dictionary = load("res://tests/e2e/ui_layout_preview.gd").table_with_seats((load("res://src/game/scenes/result/demo_view.tres") as TableView).data, players)
	var order: Array = range(1, players)
	order.insert(place - 1, 0)
	var prizes := {}
	for i in players:
		prizes[str(order[i])] = [36, 23, 15, 7, 5, 5][i]
	var steps := [{"id": "bluff5", "kind": "bluff", "need": 5, "min": 0, "coins": 5, "before": 2, "after": 5},
		{"id": "catch3", "kind": "catch", "need": 3, "min": 0, "coins": 10, "before": 1, "after": 2},
		{"id": "win1", "kind": "win", "need": 1, "min": 0, "coins": 15, "before": 0, "after": 0}]
	live["game"] = "xp%d" % Time.get_ticks_usec()
	live["result"].merge({"placements": order.map(func(s: int) -> Array: return [s]), "place": place, "prizes": prizes, "coins": prizes["0"], "final": true,
		"awards": {"0": [{"id": "lens", "count": 3, "coins": 3}, {"id": "mask", "count": 1, "coins": 2}, {"id": "series", "count": 1, "coins": 3}]},
		"standings": order.map(func(s: int) -> Dictionary: return {"seat": s, "minus": s + 1}), "contracts": {"day": "2026-12-27", "steps": steps}}, true)
	if extra.get("plain", false):
		for key: String in ["awards", "contracts", "personalStats", "moment"]:
			live["result"].erase(key)
	live["result"].merge(extra.get("result", {}), true)
	live.merge(extra.get("view", {}), true)
	if progress != null:
		live["result"]["progress"] = progress
	return live


func _run() -> void:
	DirAccess.make_dir_recursive_absolute(OUT)
	_profile.lesson_done = true
	_profile.user_id = "review"
	_profile.signed_in = true
	_profile.named = true
	var up := shot(point(7, 210, 250), point(8, 25, 275))
	for size in _sizes:
		root.size = size
		if _wants("up"):
			var scene := _open(_view(4, 2, up))
			await _shot("up-start", size)
			await _shoot_level_up(scene, "up", size, ["7", "250 / 250"], ["8", "0 / 275"])
			await create_timer(0.35).timeout
			await _shot("up-rest", size)
			await create_timer(1.5).timeout
			await _shot("up-end", size)
			_check(_says(scene) == ["8", "25 / 275"], "the rest in the new level")
			var before := _geometry(scene)
			scene.experience.tap.pressed.emit()
			await create_timer(0.1).timeout
			_check(_geometry(scene) == before, "the cloud moves nothing")
			await _shot("cloud", size)
			await _drop(scene)
		if _wants("prestige-up"):
			var scene := _open(_view(4, 1, shot(point(90, 1075, 1075, 50, 40), point(91, 0, 1075, 125, 60), [], 20)))
			await _shoot_level_up(scene, "prestige-up", size, ["90", "40 / 50"], ["91", "0 / 1 075"])
			await _drop(scene)
		if _wants("top-up"):
			var scene := _open(_view(4, 1, shot(point(99, 1070, 1075, 1625, 2000), point(100, 0, 0, 0, 2000))))
			await _shoot_level_up(scene, "top-up", size, ["99", "1 075 / 1 075"], ["100", "Максимум"])
			await _drop(scene)
		if _wants("late"):
			var view := _view(4, 2, null)
			var scene := _open(view.duplicate(true))
			await create_timer(0.9).timeout
			await _shot("late-0", size)
			var rows: Rect2 = scene.places_box.get_global_rect()
			view["result"]["progress"] = up
			scene.table_view.set_view(view.duplicate(true)) # the match context does it before it tells of a view
			scene.match_events.ev_view.emit(view, [])
			await create_timer(0.45).timeout
			await _shot("late-1", size)
			await create_timer(2.4).timeout
			_check(scene.experience.visible, "late numbers are shown")
			_check(scene.places_box.get_global_rect() == rows, "late numbers move no row")
			await _shot("late-2", size)
			await _drop(scene)
		for item: Array in [
			["prestige", _view(4, 2, shot(point(90, 1040, 1075, 50, 20), point(90, 1075, 1075, 50, 20)))],
			["top", _view(4, 1, shot(point(100, 0, 0, 0, 7000), point(100, 0, 0, 0, 7000), [["finish", 30], ["place", 40, 1]]))],
			["six", _view(6, 1, shot(point(3, 20, 150), point(3, 90, 150), [["finish", 30], ["place", 40, 1]]))],
			["shared", _view(4, 1, shot(point(12, 20, 375), point(12, 90, 375), [["finish", 30], ["place", 40, 1]]), {"plain": true, "view": {"mode": "series", "fee": 10000}, "result": {"placements": [[0, 1], [2], [3]], "coins": 165000}})],
			["friends", _view(4, 3, shot(point(2, 20, 125), point(2, 60, 125), [["finish", 30], ["place", 10, 3]]), {"plain": true, "view": {"kind": "friends"}})],
			["away", _view(4, 1, shot(point(12, 20, 375), point(12, 20, 375, 0, 12), [], 12), {"plain": true, "view": {"mode": "series", "fee": 1000}})],
			["none", _view(4, 2, null)]]:
			if _wants(item[0]):
				var scene := _open(item[1])
				await create_timer(1.9).timeout
				await _shot(item[0], size)
				if item[0] == "prestige":
					scene.experience.tap.pressed.emit()
					await create_timer(0.1).timeout
					await _shot("prestige-cloud", size)
				await _drop(scene)
		if _wants("record"):
			for progress: Variant in [up, null]:
				var live := _view(4, 2, progress)
				var order: Array = live["result"]["placements"].map(func(g: Array) -> int: return g[0])
				var extra := {}
				for key: String in ["personalStats", "contracts", "progress"]:
					if live["result"].has(key):
						extra[key] = live["result"][key]
				var record := {"id": "r", "kind": "public", "mode": "quick", "size": 4, "fee": 0, "state": "done", "seen": true, "started": 1798300000000, "ended": 1798300000000,
					"place": 2, "coins": 23, "extra": extra,
					"players": order.map(func(s: int) -> Dictionary: return {"name": live["seats"][s]["name"], "avatar": live["seats"][s].get("avatar", 0), "place": order.find(s) + 1, "minus": s + 1, "me": s == 0, "coins": live["result"]["prizes"][str(s)], "seat": s})}
				var scene: Node = load("res://src/game/scenes/result/result.tscn").instantiate()
				root.add_child(scene)
				scene.initialize({"record": record})
				await create_timer(0.5).timeout
				_check(progress == null or scene.experience.time_left() == 0.0, "the archive is still")
				await _shot("record" if progress != null else "record-old", size)
				await _drop(scene)
		if _wants("account"):
			for level: Array in [["account", 8, 25, 275, 0], ["account-90", 90, 1075, 1075, 50], ["account-100", 100, 0, 0, 0]]:
				_profile.level = level[1]
				_profile.level_xp = level[2]
				_profile.level_xp_need = level[3]
				_profile.level_prestige_need = level[4]
				_profile.prestige = 20
				_profile.completed_games = 9
				_profile.visited = true
				var scene: Node = load("res://src/game/scenes/lobby/lobby.tscn").instantiate()
				root.add_child(scene)
				scene.initialize(scene._default_data())
				scene.account_window.setup(_profile)
				scene.window_stack.open_stacked_window(scene.account_window)
				await create_timer(0.6).timeout
				await _shot(level[0], size)
				await _drop(scene)
	DirAccess.remove_absolute(ProjectSettings.globalize_path(MARKS))
	print("[xp_review] done, %d wrong" % _bad)
	quit(1 if _bad > 0 else 0)


## The full bar still on the old level, then the first frame of the new one.
func _shoot_level_up(scene: Node, label: String, size: Vector2i, held: Array, turned: Array) -> void:
	var strip: XpStrip = scene.experience
	while strip.bar.light.modulate.a == 0.0:
		await process_frame
	await _shot(label + "-full", size)
	_check(_says(scene) == held and strip.bar.share == 1.0, "%s: a full bar of the old level, not %s" % [label, _says(scene)])
	await strip.ev_level_up
	_check(_says(scene) == turned, "%s: all of the new level at once, not %s" % [label, _says(scene)])
	await _shot(label + "-turn", size)


func _says(scene: Node) -> Array:
	var strip: XpStrip = scene.experience
	return [scene.level_badge.number.text, (strip.need_value if strip.need.visible else strip.count).text]


func _wants(part: String) -> bool:
	return _only.is_empty() or part in _only


func _check(good: bool, what: String) -> void:
	if not good:
		_bad += 1
		printerr("[xp_review] WRONG: ", what)


func _geometry(scene: Node) -> Array:
	return [scene.hero, scene.places_box, scene.personal_stats, scene.contract_strip, scene.again_button].map(func(c: Control) -> Rect2: return c.get_global_rect())


func _open(view: Dictionary) -> Node:
	var scene: Node = load("res://src/game/scenes/result/result.tscn").instantiate()
	scene.marks_path = MARKS
	scene.demo_view = TableView.new()
	scene.demo_view.data = view
	scene.table_view = TableView.new()
	scene.rewards_wait_sec = 999.0 # the window of the new level has its own review: level_up_review.gd
	root.add_child(scene)
	scene.initialize(scene._default_data())
	return scene


func _drop(scene: Node) -> void:
	scene.deinit()
	scene.queue_free()
	await process_frame


func _shot(label: String, size: Vector2i) -> void:
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("%s/%s-%dx%d.png" % [OUT, label, size.x, size.y])
