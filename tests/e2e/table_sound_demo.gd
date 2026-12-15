extends SceneTree

## The whole table by ear: a deal, choosing cards, moves, both verdicts, a big pile, a four, the last
## cards, the turn's last seconds — one after another, offline. Listen live or record picture + sound:
## godot --path . --script res://tests/e2e/table_sound_demo.gd
## godot --path . --write-movie build/table-sound.avi --fixed-fps 60 --script res://tests/e2e/table_sound_demo.gd [-- --music]
## (`--music` adds the app's music at its own level.) build/table-sound.log: when each cue played.

const LOG := "res://build/table-sound.log"
const SIZE := Vector2i(390, 844)

var _lines: Array[String] = []
var _clock: float = 0.0
var _names: Dictionary[SfxCue, String] = {}


func _initialize() -> void:
	_run.call_deferred()


func _process(delta: float) -> bool:
	_clock += delta
	return false


func _run() -> void:
	DirAccess.make_dir_recursive_absolute("res://build")
	root.size = SIZE
	# The cards are chosen by the script: a real mouse over the window must not join in.
	DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_MOUSE_PASSTHROUGH, true)
	DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_NO_FOCUS, true)
	if OS.get_cmdline_user_args().has("--music"):
		var app := (load("res://src/game/scenes/app_root/root.tscn") as PackedScene).instantiate()
		var music := app.get_node("Music") as AudioStreamPlayer
		app.remove_child(music)
		app.free()
		root.add_child(music)
	var scene: Node = load("res://src/game/scenes/table/table.tscn").instantiate()
	scene.table_view.entrance_events = [
		{"t": "deal", "seat": -1, "count": 1},
		{"t": "draw", "seat": 1, "count": 5},
		{"t": "draw", "seat": 2, "count": 5},
		{"t": "draw", "seat": 3, "count": 2},
		{"t": "draw", "seat": 0, "count": 7, "cards": [8, 17, 27, 34, 38, 43, 48]},
		{"t": "turn", "seat": -1, "to": 0},
	]
	var cues: TableSfxCues = scene.sfx.cues
	for property in cues.get_property_list():
		var value: Variant = cues.get(property["name"])
		if value is SfxCue:
			_names[value] = property["name"]
		elif value is Dictionary and int(property["usage"]) & PROPERTY_USAGE_SCRIPT_VARIABLE:
			for kind in value:
				_names[value[kind]] = "%s.%s" % [property["name"], kind]
	scene.sfx.ev_played.connect(func(cue: SfxCue, step: int) -> void:
		_lines.append("%.3f %s %d" % [_clock, _names.get(cue, "?"), step]))
	_mark("deal")
	root.add_child(scene)
	scene.initialize(scene._default_data())
	# Full level, whatever this device has saved for the player (nothing is written back).
	for bus in [&"Music", &"SFX"]:
		var at := AudioServer.get_bus_index(bus)
		AudioServer.set_bus_volume_db(at, 0.0)
		AudioServer.set_bus_mute(at, false)
	await _idle(scene)
	_mark("choose")
	var hand := scene.hand as HandView
	for index in [0, 1, 2, 3, 3, 2, 1]:
		_tap(hand.fan.get_child(index) as CardFace)
		await _wait(0.28)
	_tap(hand.fan.get_child(1) as CardFace)
	await _wait(0.2)
	_tap(hand.fan.get_child(2) as CardFace)
	await _wait(0.6)
	var view: Dictionary = scene.demo_view.data.duplicate(true)
	view["hand"] = [34, 38, 43, 48]
	view["seats"][0]["cards"] = 4
	view["deal"]["last"] = 0
	view["deal"]["actor"] = 1
	view["deal"]["pile"] = 14
	await _play(scene, "my move", view, [{"t": "play", "seat": 0, "count": 3, "cards": [8, 17, 27], "rank": 11}, {"t": "turn", "seat": 0, "to": 1}])
	view["seats"][1]["cards"] = 3
	view["deal"]["last"] = 1
	view["deal"]["actor"] = 0
	view["deal"]["pile"] = 16
	view["deal"]["packet"] = 2
	await _play(scene, "opponent's move, my turn", view, [{"t": "play", "seat": 1, "count": 2, "rank": 11}, {"t": "turn", "seat": 1, "to": 0}])
	var reveal: Dictionary = view.duplicate(true)
	reveal["deal"]["phase"] = "reveal"
	reveal["deal"]["reveal"] = {"card": 45, "truth": true, "checker": 0, "loser": 0, "count": 11}
	await _play(scene, "check: truth", reveal, [{"t": "reveal", "seat": 0, "card": 45, "truth": true, "loser": 0, "count": 11, "rank": 11}])
	var cards: Array = [34, 38, 43, 48, 9, 10, 20, 30, 31, 40, 50]
	view["hand"] = cards
	view["seats"][0]["cards"] = cards.size()
	view["deal"]["pile"] = 0
	view["deal"]["packet"] = 0
	await _play(scene, "I take the pile, a four burns", view, [
		{"t": "collect", "seat": 0, "count": 11, "cards": [44, 45, 46, 47, 9, 10, 20, 30, 31, 40, 50]},
		{"t": "four", "seat": 0, "rank": 11, "count": 4, "cards": [44, 45, 46, 47]},
	])
	var left := int(view["seats"][3]["cards"])
	view["seats"][3]["cards"] = 0
	view["deal"]["last"] = 3
	view["deal"]["actor"] = 0
	view["deal"]["packet"] = left
	view["deal"]["pile"] = left
	await _play(scene, "last cards", view, [{"t": "play", "seat": 3, "count": left, "rank": 11}, {"t": "turn", "seat": 3, "to": 0}])
	reveal = view.duplicate(true)
	reveal["deal"]["phase"] = "reveal"
	reveal["deal"]["reveal"] = {"card": 2, "truth": false, "checker": 0, "loser": 3, "count": left}
	await _play(scene, "check: bluff", reveal, [{"t": "reveal", "seat": 0, "card": 2, "truth": false, "loser": 3, "count": left, "rank": 11}])
	view["seats"][3]["cards"] = left
	view["deal"]["pile"] = 0
	view["deal"]["packet"] = 0
	await _play(scene, "the bluffer takes it", view, [{"t": "collect", "seat": 3, "count": left}])
	_mark("countdown")
	for seconds in range(5, 0, -1):
		scene.sfx.time_left(seconds)
		await _wait(1.0)
	await _wait(0.8)
	var file := FileAccess.open(LOG, FileAccess.WRITE)
	file.store_string("\n".join(_lines))
	file.close()
	quit()


func _mark(what: String) -> void:
	_lines.append("%.3f # %s" % [_clock, what])


func _wait(seconds: float) -> void:
	await create_timer(seconds).timeout


func _idle(scene: Node) -> void:
	while scene.get("_busy"):
		await process_frame
	await _wait(0.7)


func _play(scene: Node, what: String, view: Dictionary, events: Array) -> void:
	_mark(what)
	scene.match_events.ev_view.emit(view.duplicate(true), events)
	await _idle(scene)


func _tap(card: CardFace) -> void:
	var point := card.corner_suit.get_global_transform_with_canvas() * (card.corner_suit.size * 0.5)
	point = root.get_final_transform() * point
	for pressed in [true, false]:
		var event := InputEventMouseButton.new()
		event.button_index = MOUSE_BUTTON_LEFT
		event.pressed = pressed
		event.position = point
		event.global_position = point
		root.push_input(event)
