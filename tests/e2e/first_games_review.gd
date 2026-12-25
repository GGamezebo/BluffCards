extends SceneTree

## Help of the first two real games frame by frame, offline (opens a window):
##   godot --path . --script res://tests/e2e/first_games_review.gd
## → build/first-games/<moment>-<players>p-<w>x<h>.png (`-- --sizes=390x844,1920x1080`, `--out=<dir>`).
##   start-<s>   the first game opens: Masha's plate about the clock over the deal, at s seconds
##   reply-<s>   the player answers: «Проверь карту», «или переведи», lights back to normal
##   open-<s>    the player opens a round · open-chosen cards chosen before the second cloud
##   check       the last cards can only be checked
##   four-<whose> Masha's plate after a collected four

const SIZES: Array[Vector2i] = [Vector2i(390, 844), Vector2i(768, 1024), Vector2i(1280, 800)]

var _out := "res://build/first-games"
var _sizes: Array[Vector2i] = SIZES.duplicate()


func _initialize() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):
			_out = arg.trim_prefix("--out=")
		elif arg.begins_with("--sizes="):
			_sizes.clear()
			for item in arg.trim_prefix("--sizes=").split(","):
				var wh := item.split("x")
				_sizes.append(Vector2i(int(wh[0]), int(wh[1])))
	_run.call_deferred()


func _run() -> void:
	DirAccess.make_dir_recursive_absolute(_out)
	var demo: Dictionary = (load("res://src/game/scenes/table/demo_view.tres") as TableView).data
	for dimensions in _sizes:
		root.size = dimensions
		for players: int in [4, 6]:
			var tag := "%dp-%dx%d" % [players, dimensions.x, dimensions.y]
			var view := _with_seats(demo, players)
			view["completed_games"] = 0
			await _moments(view, "reply", tag, [0.7, 2.4, 4.3, 7.0])
			var last := view.duplicate(true)
			last["deal"]["mandatory"] = true
			await _moments(last, "check", tag, [0.9])
			var opening := view.duplicate(true)
			opening["deal"].merge({"phase": "open", "opener": 0, "pile": 0, "packet": 0, "packets": [], "claim": -1}, true)
			await _moments(opening, "open", tag, [0.7, 2.4, 4.3])
			var table := await _open(opening)
			await create_timer(0.7).timeout
			table._selected.assign(view["hand"].slice(0, 2))
			table._render()
			await create_timer(0.6).timeout
			await _shot("open-chosen-%s" % tag)
			await _close(table)
			if players == 4:
				await _start(view, tag)
				await _four(view, tag, 0)
				await _four(view, tag, 2)
	quit()


func _moments(view: Dictionary, what: String, tag: String, moments: Array) -> void:
	var table := await _open(view)
	var at := 0.0
	for moment: float in moments:
		await create_timer(moment - at).timeout
		at = moment
		await _shot("%s-%02d-%s" % [what, roundi(moment * 10.0), tag])
	await _close(table)


## A game from its deal, the player moves first.
func _start(view: Dictionary, tag: String) -> void:
	var dealt := view.duplicate(true)
	dealt["deal"].merge({"phase": "open", "opener": 0, "pile": 0, "packet": 0, "packets": [], "claim": -1, "dead": [], "turn_left": 20.0}, true)
	for seat: Dictionary in dealt["seats"]:
		seat["minus"] = []
		seat["cards"] = 7
	var events: Array = [{"t": "deal", "seat": -1, "count": 1}]
	for seat: int in [1, 2, 3]:
		events.append({"t": "draw", "seat": seat, "count": 7})
	events.append({"t": "draw", "seat": 0, "count": 7, "cards": dealt["hand"]})
	events.append({"t": "turn", "seat": -1, "to": 0})
	var table := await _open(dealt, events)
	var began := Time.get_ticks_msec()
	var at := 0.0
	for moment: float in [0.7, 1.6, 2.6, 3.8, 4.8, 5.6]:
		await create_timer(moment - at).timeout
		at = moment
		await _shot("start-%02d-%s" % [roundi(moment * 10.0), tag])
	while table._busy:
		await process_frame
	print("[first-games] the deal and the plate take %.1f s, %.1f s of the turn are left" % [(Time.get_ticks_msec() - began) / 1000.0, table._turn_left])
	await _close(table)


func _four(view: Dictionary, tag: String, seat: int) -> void:
	var table := await _open(view)
	var next := view.duplicate(true)
	next["deal"].merge({"phase": "open", "opener": 1, "actor": 1, "pile": 0, "packet": 0, "packets": [], "claim": -1}, true)
	table.match_events.ev_view.emit(next, [{"t": "four", "seat": seat, "rank": 9}, {"t": "turn", "seat": 0, "to": 1}])
	while not table.first_games.plate.is_open():
		await process_frame
	await create_timer(1.8).timeout
	await _shot("four-%s-%s" % ["own" if seat == 0 else "their", tag])
	await _close(table)


func _with_seats(demo: Dictionary, count: int) -> Dictionary:
	var view: Dictionary = demo.duplicate(true)
	while view["seats"].size() < count:
		var seat: Dictionary = view["seats"][1].duplicate(true)
		seat["seat"] = view["seats"].size()
		seat["avatar"] = view["seats"].size() + 1
		seat["name"] = "Игрок %d" % (view["seats"].size() + 1)
		view["seats"].append(seat)
	return view


func _open(view: Dictionary, entrance: Array = []) -> Node:
	var scene: Node = load("res://src/game/scenes/table/table.tscn").instantiate()
	scene.demo_view = TableView.new()
	scene.demo_view.data = view.duplicate(true)
	scene.table_view.entrance_events = entrance.duplicate(true)
	root.add_child(scene)
	scene.initialize(scene._default_data())
	await process_frame
	return scene


func _close(scene: Node) -> void:
	scene.deinit()
	scene.queue_free()
	await process_frame


func _shot(label: String) -> void:
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("%s/%s.png" % [_out, label])
