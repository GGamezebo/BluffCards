extends SceneTree

## «Путь игрока» offline in every state: godot --path . --script res://tests/e2e/player_path_review.gd
## [-- --sizes=934x1684,390x844 --only=mock,range] → build/player-path/<shot>-<w>x<h>.png
## `mock` = the data of .claude/plans/progress/refs/player-path-rewards.png at 934x1684; compare with
## python .claude/utils/compare_player_path.py. Prizes of `seven` exist only here.

const OUT := "res://build/player-path"
const CATALOGUE: Array[Dictionary] = [
	{"level": 2, "kind": "title", "id": "guest"}, {"level": 3, "kind": "phrase", "id": "your_move"},
	{"level": 5, "kind": "title", "id": "regular"}, {"level": 7, "kind": "emoji", "id": "wink"},
	{"level": 10, "kind": "title", "id": "sharper"}, {"level": 10, "kind": "throw", "id": "cake"},
	{"level": 15, "kind": "title", "id": "virtuoso"}]

var _sizes: Array[Vector2i] = [Vector2i(934, 1684), Vector2i(390, 844), Vector2i(320, 568), Vector2i(1280, 800)]
var _only: PackedStringArray = []
var _profile := PlayerProfile.new()
var _tilt := Tilt.new()
var _window: PathWindow


func _initialize() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--sizes="):
			_sizes.clear()
			for item in arg.trim_prefix("--sizes=").split(","):
				_sizes.append(Vector2i(int(item.get_slice("x", 0)), int(item.get_slice("x", 1))))
		elif arg.begins_with("--only="):
			_only = arg.trim_prefix("--only=").split(",")
	_run.call_deferred()


## A player of this level who owns every prize up to it.
static func data(level: int, xp: int, need: int, title: String, more: Dictionary = {}) -> Dictionary:
	var out := {"user_id": "review", "name": "Маша", "avatar": 1, "level": level, "level_xp": xp, "level_xp_need": need, "title": title, "prestige": 0, "level_prestige_need": 0,
		"level_rewards": CATALOGUE.duplicate(true), "level_items": CATALOGUE.filter(func(item: Dictionary) -> bool: return item["level"] <= level)}
	out.merge(more, true)
	return out


func _run() -> void:
	DirAccess.make_dir_recursive_absolute(OUT)
	for size in _sizes:
		root.size = size
		_window = load("res://src/game/scenes/lobby/path/path_window.tscn").instantiate()
		_window.profile = _profile
		_window.online_events = OnlineEvents.new()
		_window.tilt = _tilt
		_window.preview.tilt = _tilt
		root.add_child(_window)
		await _shot("mock", size, data(9, 210, 300, "regular"))
		await _shot("range", size, data(9, 210, 300, "regular"), func() -> void: await _tap(11))
		await _shot("active", size, data(9, 210, 300, "regular"), func() -> void: await _tap(5))
		await _shot("idle", size, data(9, 210, 300, "regular"), func() -> void: await _tap(2))
		await _shot("wink", size, data(9, 210, 300, "regular"), func() -> void: await _tap(7))
		await _shot("locked", size, data(9, 210, 300, "regular"), func() -> void: await _tap(10))
		await _shot("cake", size, data(9, 210, 300, "regular"), func() -> void:
			await _tap(10)
			(_window.preview.tokens.get_child(1) as Button).pressed.emit()
			await create_timer(0.9).timeout)
		await _shot("saving", size, data(9, 210, 300, "regular"), func() -> void:
			await _tap(2)
			_window.preview.primary.pressed.emit())
		await _shot("failed", size, data(9, 210, 300, "regular"), func() -> void:
			await _tap(2)
			_window.preview.primary.pressed.emit()
			_window.preview.fail())
		await _shot("prize", size, data(10, 40, 340, "regular"))
		await _shot("one", size, data(1, 0, 100, ""))
		await _shot("prestige", size, data(90, 21000, 21000, "virtuoso", {"prestige": 1250, "level_prestige_need": 2000}))
		await _shot("max", size, data(100, 0, 0, "virtuoso"))
		var seven: Array = CATALOGUE.map(func(item: Dictionary) -> Dictionary: return {"level": 10, "kind": item["kind"], "id": item["id"]})
		var few := seven.slice(0, 2)
		await _shot("seven", size, data(9, 210, 300, "guest", {"level_rewards": seven, "level_items": few}))
		await _shot("choice", size, data(10, 0, 300, "guest", {"level_rewards": seven, "level_items": few}), func() -> void: await _tap(10))
		_tilt.lean = Vector2.RIGHT
		await _shot("lean", size, data(9, 210, 300, "regular"))
		_tilt.lean = Vector2.ZERO
		_window.queue_free()
		await process_frame
	quit()


func _tap(level: int) -> void:
	for row: PathRow in _window.rows.get_children():
		if row.level == level and row.button != null:
			row.button.pressed.emit()
			await create_timer(0.3).timeout
			return


func _shot(shot: String, size: Vector2i, player: Dictionary, act: Callable = Callable()) -> void:
	if not _only.is_empty() and not shot in _only:
		return
	_window.preview.hide()
	_window._user = "" # as if the screen had just been opened
	_profile.apply(player)
	await _window.on_window_enter()
	if act.is_valid():
		await act.call()
	for i in 4:
		await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("%s/%s-%dx%d.png" % [OUT, shot, size.x, size.y])
