extends SceneTree

## The staged first mission played through in the whole app with real taps, no server needed:
##   godot --path . --script res://tests/e2e/lesson_review.gd
## Shots of every plate, task and of the fast forward → build/lesson-review/<nn>_<what>.png (~70 s,
## opens a window). `-- --size=1920x1080` sets the window, `-- --out=<dir>` the folder,
## `-- --reading=1.5` how long a plate or a task stays before the tap (seconds).
## A film: add `--write-movie build/lesson.avi --fixed-fps 30` before `--script`.
## Set BLUFF_NAKAMA_HOST=127.0.0.1 and BLUFF_NAKAMA_PORT=1 to be sure it runs offline.

const LIMIT_SEC := 240.0

var _out := "res://build/lesson-review"
var _size := Vector2i(390, 844)
var _reading := 1.0
var _shot_index := 0
var _main: Node


func _initialize() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):
			_out = arg.trim_prefix("--out=")
		elif arg.begins_with("--size="):
			var wh := arg.trim_prefix("--size=").split("x")
			_size = Vector2i(int(wh[0]), int(wh[1]))
		elif arg.begins_with("--reading="):
			_reading = float(arg.trim_prefix("--reading="))
	_run.call_deferred()


func _run() -> void:
	DirAccess.make_dir_recursive_absolute(_out)
	root.size = _size
	_main = (load("res://main.tscn") as PackedScene).instantiate()
	root.add_child(_main)
	current_scene = _main
	await _until(func() -> bool: return _scene("Lobby") != null)
	await create_timer(1.0).timeout
	var events := load("res://src/game/scenes/online/online_events.tres") as OnlineEvents
	events.ev_start_lesson.emit()
	await _until(func() -> bool: return _scene("Lesson") != null and _scene("Table") != null)
	var lesson := _scene("Lesson")
	var table := _scene("Table")
	print("[lesson] table inside the branch: ", lesson.is_ancestor_of(table), ", lobby closed: ", _scene("Lobby") == null)
	var plate: ComicPlate = lesson.plate
	var lapse: TimeLapse = lesson.time_lapse
	var last_cue := ""
	var won := false
	while not won:
		await process_frame
		if plate.is_open():
			await _until(func() -> bool: return plate._ready_to_close)
			await create_timer(0.4).timeout
			_shot("plate")
			await create_timer(_reading).timeout
			won = plate.second_button.visible
			await _tap(plate.second_button if won else plate.action_button)
			if not won:
				await _until(func() -> bool: return not plate.is_open())
			continue
		if lapse.running():
			await _film(lapse)
			continue
		var cue: String = table.lesson_cue.label.text if table.lesson_cue.visible else ""
		if cue.is_empty() or cue == last_cue:
			continue
		last_cue = cue
		await create_timer(0.5).timeout
		_shot("task")
		await create_timer(_reading).timeout
		if table._can_check():
			await _tap(table.trick.backs.get_child(1))
			await create_timer(1.1, true, false, true).timeout
			_shot("caught")
		elif table._can_select():
			for card in table._lesson_cards():
				for face: CardFace in table.hand.fan.get_children():
					if face.card == card:
						await _tap(face)
				await create_timer(0.15).timeout
			if table.picker.is_visible_in_tree():
				_shot("rank")
				await _tap(_rank_button(table.picker, "В"))
				await create_timer(0.3).timeout
			_shot("chosen")
			var button: Button = table.declare_button if table.declare_button.visible else table.transfer_button
			await _tap(button)
			for i in 14:
				await create_timer(0.9).timeout
				if plate.is_open() or lapse.running() or table._can_check() or table._can_select():
					break
				_shot("answer")
	await _until(func() -> bool: return _scene("Lobby") != null)
	await create_timer(0.8).timeout
	_shot("lobby")
	print("[lesson] done, branch closed: ", not is_instance_valid(lesson), ", speed ", Engine.time_scale)
	quit()


## Shots through the fast forward, in real time.
func _film(lapse: TimeLapse) -> void:
	for i in 40:
		if not lapse.running():
			break
		_shot("lapse")
		await create_timer(0.45, true, false, true).timeout


func _scene(scene_name: String) -> Node:
	var found := _main.find_child(scene_name, true, false)
	return found if found != null and not found.is_queued_for_deletion() else null


func _rank_button(picker: Node, label: String) -> Control:
	for button in picker.find_children("*", "BaseButton", true, false):
		if button.get("text") == label:
			return button
		for child in button.find_children("*", "Label", true, false):
			if (child as Label).text == label:
				return button
	return null


func _until(ready: Callable) -> void:
	var waited := 0.0
	while not ready.call():
		await process_frame
		waited += root.get_process_delta_time()
		if waited > LIMIT_SEC:
			_shot("timeout")
			printerr("[lesson] timed out")
			quit(1)
			return


func _tap(control: Control) -> void:
	var pos := control.get_global_transform_with_canvas() * (control.size * Vector2(0.5, 0.3))
	for pressed: bool in [true, false]:
		var event := InputEventMouseButton.new()
		event.position = pos
		event.button_index = MOUSE_BUTTON_LEFT
		event.pressed = pressed
		root.push_input(event, true)
		await process_frame


func _shot(what: String) -> void:
	_shot_index += 1
	root.get_texture().get_image().save_png(_out.path_join("%02d_%s.png" % [_shot_index, what]))
