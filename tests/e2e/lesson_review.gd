extends SceneTree

## The first mission (the duel against Masha) played through in the whole app with real taps, no
## server needed:
##   godot --path . --script res://tests/e2e/lesson_review.gd
## Shots of every plate, turn and answer → build/lesson-review/<nn>_<what>.png, the length of every
## deal in the output (opens a window). `-- --size=1920x1080` sets the window, `-- --out=<dir>` the
## folder, `-- --seed=8` the deal, `-- --thinking=2` the player's seconds per move, `-- --moves=2`
## stops after the first moves of the player (Masha's phrases step by step), `-- --web-font` = the font
## a phone shows in the browser (no system serif there).
## A film: add `--write-movie build/lesson.avi --fixed-fps 30` before `--script`.
## Set BLUFF_NAKAMA_HOST=127.0.0.1 and BLUFF_NAKAMA_PORT=1 to be sure it runs offline.

const LIMIT_SEC := 240.0

var _out := "res://build/lesson-review"
var _size := Vector2i(390, 844)
var _thinking := 2.0
var _seed := 3
var _most_moves := 0
var _rng := RandomNumberGenerator.new()
## The player of the review: lies and doubts a lot, lays as much as there is.
var _beginner := LessonDuelConfig.new()
var _shot_index := 0
var _main: Node


func _initialize() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):
			_out = arg.trim_prefix("--out=")
		elif arg.begins_with("--size="):
			var wh := arg.trim_prefix("--size=").split("x")
			_size = Vector2i(int(wh[0]), int(wh[1]))
		elif arg.begins_with("--thinking="):
			_thinking = float(arg.trim_prefix("--thinking="))
		elif arg == "--web-font":
			var serif := (load("res://src/ui/theme/noir_theme.tres") as Theme).get_font("font", "NoirBubbleLabel") as SystemFont
			serif.font_names = PackedStringArray()
		elif arg.begins_with("--moves="):
			_most_moves = int(arg.trim_prefix("--moves="))
		elif arg.begins_with("--seed="):
			_seed = int(arg.trim_prefix("--seed="))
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
	# The closing lobby has a node «Table» of its own: only the one of the lesson counts.
	await _until(func() -> bool: return _scene("Lesson") != null and _scene("Lesson").find_child("Table", true, false) != null)
	var lesson := _scene("Lesson")
	var table := lesson.find_child("Table", true, false)
	print("[lesson] table inside the branch: ", lesson.is_ancestor_of(table), ", lobby closed: ", _scene("Lobby") == null)
	lesson._rng.seed = _seed
	_rng.seed = _seed
	_beginner.most_cards = LessonDuel.FOUR + 1
	var plate: ComicPlate = lesson.plate
	var won := false
	var started := Time.get_ticks_msec()
	var moves := 0
	while not won:
		await process_frame
		if plate.is_open():
			await _until(func() -> bool: return plate._ready_to_close)
			await create_timer(0.25).timeout
			_shot("plate")
			if not plate.actions.visible:
				await _until(func() -> bool: return not plate.is_open())
				continue
			if plate.second_button.visible:
				print("[lesson] deal over in %.0f s, %d moves of the player, «%s»" % [(Time.get_ticks_msec() - started) / 1000.0, moves, plate.title_label.text])
				await create_timer(0.8).timeout
			won = plate._plate == lesson.win_plate
			await _tap(plate.third_button if won else plate.action_button)
			started = Time.get_ticks_msec()
			moves = 0
			if not won:
				await _until(func() -> bool: return not plate.is_open())
			continue
		if not table._my_turn():
			continue
		await create_timer(0.7).timeout
		_shot("turn")
		var cue: LessonCue = table.lesson_cue
		while not cue.light().is_empty():
			var shown := cue._index
			await _until(func() -> bool: return cue._index != shown)
			await create_timer(0.7).timeout
			_shot("phrase")
		await create_timer(_thinking).timeout
		moves += 1
		await _move(lesson, table)
		await create_timer(0.9).timeout
		if not plate.is_open():
			_shot("answer")
		if moves == _most_moves:
			quit()
			return
	await _until(func() -> bool: return _scene("Lobby") != null)
	await create_timer(0.8).timeout
	_shot("lobby")
	print("[lesson] done, branch closed: ", not is_instance_valid(lesson))
	quit()


## A beginner's move by taps: cards of the packet or of the hand (with a rank when it opens).
func _move(lesson: Node, table: Node) -> void:
	var duel: LessonDuel = lesson._duel
	var move := MashaBot.decide(duel.seat_view(LessonDuel.PLAYER), _beginner, _rng)
	if move.has("pick"):
		await _tap(table.trick.backs.get_child(move["pick"]))
		return
	for card: int in move["cards"]:
		for face: CardFace in table.hand.fan.get_children():
			if face.card == card:
				await _tap(face)
		await create_timer(0.2).timeout
	if table.picker.is_visible_in_tree():
		await _tap(table.picker._buttons[move["rank"]])
		await create_timer(0.3).timeout
	_shot("chosen")
	await _tap(table.declare_button if table.declare_button.visible else table.transfer_button)


func _scene(scene_name: String) -> Node:
	var found := _main.find_child(scene_name, true, false)
	return found if found != null and not found.is_queued_for_deletion() else null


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
