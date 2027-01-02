extends SceneTree

## Real gameplay for the promo reel: scripted scenes on the game's own table, offline, in English.
## godot --path . --language en --fixed-fps 60 --script res://promo-video/tools/capture_gameplay.gd -- --take=duel
## → build/promo/<take>/00000.jpg… (the engine's own movie writer keeps the small window of the project).
## Takes: duel, lie, throws, four, halls, result. `marks-<take>.txt` = frame number of each moment.

const SIZE := Vector2i(1080, 2340)

var _take := "duel"
var _out := "res://build/promo"
var _marks: Array[String] = []
var _frame := 0
var _jobs: Array[int] = []
var _recording := true
var _finger: Panel
var _events: MatchEvents


func _initialize() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--take="):
			_take = arg.trim_prefix("--take=")
		elif arg.begins_with("--out="):
			_out = arg.trim_prefix("--out=")
	_run.call_deferred()


func _process(_delta: float) -> bool:
	return false


func _record() -> void:
	while _recording:
		await RenderingServer.frame_post_draw
		var image := root.get_texture().get_image()
		_jobs.append(WorkerThreadPool.add_task(image.save_jpg.bind("%s/%s/%05d.jpg" % [_out, _take, _frame], 0.96)))
		_frame += 1
		if _jobs.size() > 12:
			WorkerThreadPool.wait_for_task_completion(_jobs.pop_front())


func _run() -> void:
	DirAccess.make_dir_recursive_absolute(_out.path_join(_take))
	DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_BORDERLESS, true)
	DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_MOUSE_PASSTHROUGH, true)
	DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_NO_FOCUS, true)
	root.size = SIZE
	_add_finger()
	await process_frame
	await process_frame
	_record()
	await call("_" + _take)
	_mark("end")
	_recording = false
	await process_frame
	var file := FileAccess.open("%s/marks-%s.txt" % [_out, _take], FileAccess.WRITE)
	file.store_string("\n".join(_marks))
	file.close()
	for job in _jobs:
		WorkerThreadPool.wait_for_task_completion(job)
	quit()


# ------------------------------------------------------------------ takes

## Masha claims three kings; I open one card: a bluff, she takes the pile and a tomato.
func _duel() -> void:
	var view := _base()
	view["deal"].merge({"actor": 3, "last": 2, "pile": 8, "packet": 2}, true)
	view["seats"][3]["cards"] = 5
	var scene := await _open(view)
	view["seats"][3]["cards"] = 2
	view["deal"].merge({"actor": 0, "last": 3, "pile": 11, "packet": 3}, true)
	await _play(scene, "masha plays", view, [{"t": "play", "seat": 3, "count": 3, "rank": 11}, {"t": "turn", "seat": 3, "to": 0}])
	await _wait(0.5)
	_mark("tap check")
	await _tap(scene.check_button)
	await _wait(0.9)
	_mark("tap card")
	await _tap(scene.trick.backs.get_child(1))
	await _wait(0.35)
	var reveal := view.duplicate(true)
	reveal["deal"]["phase"] = "reveal"
	reveal["deal"]["reveal"] = {"card": 2, "truth": false, "checker": 0, "loser": 3, "count": 11}
	await _play(scene, "reveal", reveal, [{"t": "reveal", "seat": 0, "card": 2, "truth": false, "loser": 3, "count": 11, "rank": 11}])
	view["seats"][3]["cards"] = 13
	view["deal"].merge({"pile": 0, "packet": 0}, true)
	await _play(scene, "masha takes", view, [{"t": "collect", "seat": 3, "count": 11}])
	_mark("tomato")
	_events.ev_reaction.emit({"seat": 0, "kind": "throw", "id": 0, "target": 3})
	await _wait(2.2)


## I lay one king and two lies; Max opens the only king and takes the pile.
func _lie() -> void:
	var view := _base()
	view["hand"] = [8, 17, 27, 34, 38, 44, 48]
	view["deal"].merge({"actor": 0, "last": 1, "pile": 9, "packet": 2}, true)
	var scene := await _open(view)
	for index in [5, 1, 2]:
		_mark("choose")
		await _tap(scene.hand.fan.get_child(index))
		await _wait(0.3)
	await _wait(0.4)
	_mark("tap play")
	await _tap(scene.transfer_button)
	await _wait(0.15)
	view["hand"] = [8, 34, 38, 48]
	view["seats"][0]["cards"] = 4
	view["deal"].merge({"actor": 2, "last": 0, "pile": 12, "packet": 3}, true)
	await _play(scene, "i play", view, [{"t": "play", "seat": 0, "count": 3, "cards": [44, 17, 27], "rank": 11}, {"t": "turn", "seat": 0, "to": 2}])
	_mark("max doubts")
	_events.ev_reaction.emit({"seat": 2, "kind": "phrase", "id": 4, "target": -1})
	await _wait(1.6)
	var reveal := view.duplicate(true)
	reveal["deal"]["phase"] = "reveal"
	reveal["deal"]["reveal"] = {"card": 44, "truth": true, "checker": 2, "loser": 2, "count": 12}
	await _play(scene, "reveal", reveal, [{"t": "reveal", "seat": 2, "card": 44, "truth": true, "loser": 2, "count": 12, "rank": 11}])
	view["seats"][2]["cards"] = 17
	view["deal"].merge({"pile": 0, "packet": 0}, true)
	await _play(scene, "max takes", view, [{"t": "collect", "seat": 2, "count": 12}])
	_mark("laugh")
	_events.ev_reaction.emit({"seat": 2, "kind": "emoji", "id": 2, "target": -1})
	await _wait(1.6)


func _throws() -> void:
	var view := _base()
	var scene := await _open(view)
	for shot: Array in [[0, 0, 3], [1, 2, 2], [3, 3, 1], [0, 5, 2], [2, 0, 1], [0, 2, 3], [1, 4, 3], [3, 1, 0]]:
		_mark("throw %d" % shot[1])
		_events.ev_reaction.emit({"seat": shot[0], "kind": "throw", "id": shot[1], "target": shot[2]})
		await _wait(0.42)
	for shot: Array in [[1, 0], [2, 2], [3, 5]]:
		_mark("emoji %d" % shot[1])
		_events.ev_reaction.emit({"seat": shot[0], "kind": "emoji", "id": shot[1], "target": -1})
		await _wait(0.3)
	await _wait(1.6)
	scene.queue_free()


## The big pile lands in my hand and a four burns.
func _four() -> void:
	var view := _base()
	view["hand"] = [34, 38, 43, 48]
	view["seats"][0]["cards"] = 4
	view["deal"].merge({"actor": 0, "pile": 15, "packet": 3}, true)
	var scene := await _open(view)
	var cards: Array = [34, 38, 43, 48, 9, 10, 13, 20, 22, 29, 30, 31, 40, 50, 51]
	view["hand"] = cards
	view["seats"][0]["cards"] = cards.size()
	view["deal"].merge({"pile": 0, "packet": 0}, true)
	await _play(scene, "collect", view, [
		{"t": "collect", "seat": 0, "count": 15, "cards": [44, 45, 46, 47, 9, 10, 13, 20, 22, 29, 30, 31, 40, 50, 51]},
		{"t": "four", "seat": 0, "rank": 11, "count": 4, "cards": [44, 45, 46, 47]},
	])


## The six-player tournament tables, one packet on each.
func _halls() -> void:
	for fee: int in [100, 500, 2500, 10000, 50000]:
		var view := _base()
		for i in [4, 5]:
			var seat: Dictionary = view["seats"][1].duplicate(true)
			seat.merge({"seat": i, "id": "u%d" % i, "avatar": i + 1, "name": ["Leo", "Nika"][i - 4], "minus": []}, true)
			view["seats"].append(seat)
		view["seats"][3]["cards"] = 5
		view.merge({"size": 6, "mode": "series", "fee": fee, "deal_no": 1}, true)
		view["deal"].merge({"actor": 3, "last": 2, "pile": 8, "packet": 2}, true)
		_mark("hall %d" % fee)
		var scene := await _open(view)
		view["seats"][3]["cards"] = 2
		view["deal"].merge({"actor": 4, "last": 3, "pile": 11, "packet": 3}, true)
		await _play(scene, "play", view, [{"t": "play", "seat": 3, "count": 3, "rank": 11}])
		scene.deinit()
		scene.queue_free()
		await process_frame


func _result() -> void:
	var scene: Node = load("res://src/game/scenes/result/result.tscn").instantiate()
	_mark("result")
	root.add_child(scene)
	scene.initialize(scene._default_data())
	await _wait(4.0)


# ------------------------------------------------------------------ helpers

func _base() -> Dictionary:
	var view: Dictionary = (load("res://src/game/scenes/table/demo_view.tres") as TableView).data.duplicate(true)
	view["seats"][0]["name"] = "You"
	return view


func _open(view: Dictionary) -> Node:
	var scene: Node = load("res://src/game/scenes/table/table.tscn").instantiate()
	scene.demo_view = TableView.new()
	scene.demo_view.data = view.duplicate(true)
	_events = scene.match_events
	root.add_child(scene)
	scene.initialize(scene._default_data())
	scene.sfx.ev_played.connect(func(cue: SfxCue, _step: int) -> void: _mark("  sfx " + cue.resource_path.get_file()))
	await _wait(0.9)
	_mark("open")
	return scene


func _play(scene: Node, what: String, view: Dictionary, events: Array) -> void:
	_mark(what)
	_events.ev_view.emit(view.duplicate(true), events)
	await process_frame
	while scene.get("_busy"):
		await process_frame
	await _wait(0.35)


func _mark(what: String) -> void:
	_marks.append("%d %s" % [_frame, what])


func _wait(seconds: float) -> void:
	await create_timer(seconds).timeout


## A soft ring where the finger goes down.
func _add_finger() -> void:
	var layer := CanvasLayer.new()
	layer.layer = 100
	root.add_child(layer)
	_finger = Panel.new()
	_finger.size = Vector2(110, 110)
	_finger.pivot_offset = _finger.size * 0.5
	_finger.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_finger.modulate.a = 0.0
	var look := StyleBoxFlat.new()
	look.bg_color = Color(1, 1, 1, 0.32)
	look.border_color = Color(1, 1, 1, 0.95)
	look.set_border_width_all(5)
	look.set_corner_radius_all(55)
	look.anti_aliasing_size = 1.5
	_finger.add_theme_stylebox_override("panel", look)
	layer.add_child(_finger)


func _tap(control: Control) -> void:
	var pos := control.get_global_transform_with_canvas() * (control.size * Vector2(0.5, 0.3))
	_finger.position = pos - _finger.size * 0.5
	_finger.scale = Vector2.ONE * 1.7
	var down := create_tween().set_parallel()
	down.tween_property(_finger, "modulate:a", 1.0, 0.1)
	down.tween_property(_finger, "scale", Vector2.ONE * 0.85, 0.14).set_ease(Tween.EASE_OUT)
	await down.finished
	for pressed: bool in [true, false]:
		var event := InputEventMouseButton.new()
		event.position = pos
		event.button_index = MOUSE_BUTTON_LEFT
		event.pressed = pressed
		root.push_input(event, true)
		await process_frame
	var up := create_tween().set_parallel()
	up.tween_property(_finger, "modulate:a", 0.0, 0.25)
	up.tween_property(_finger, "scale", Vector2.ONE * 1.4, 0.25)
