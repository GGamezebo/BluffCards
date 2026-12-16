extends SceneTree

## Frame-by-frame record of table flights, to catch blinks a person sees but a test misses:
## godot --path . --script res://tests/e2e/table_motion_frames.gd [-- --size=390x844 --every=1 --slow=4]
## (`--slow=N` runs the game N times slower, so short handovers get several frames.)
## Plays the demo table's own move, an opponent's, then an own opening move (rank picker up), each followed by the turn hand-off, and
## writes build/motion-frames/<step>-<frame>.png plus build/motion-frames/frames.log: one line per
## frame with what is visible on the cloth (`backs` resting packet cards and their summed alpha,
## `air` packet flights, `stack` outgoing stand-ins, `pile`) — a card count that dips and comes back is a blink.

const OUT := "res://build/motion-frames"

var _log: Array[String] = []
var _every: int = 1


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var size := Vector2i(390, 844)
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--size="):
			var parts := arg.trim_prefix("--size=").split("x")
			size = Vector2i(int(parts[0]), int(parts[1]))
		elif arg.begins_with("--slow="):
			Engine.time_scale = 1.0 / maxf(1.0, float(arg.trim_prefix("--slow=")))
		elif arg.begins_with("--every="):
			_every = maxi(1, int(arg.trim_prefix("--every=")))
	DirAccess.make_dir_recursive_absolute(OUT)
	for file in DirAccess.get_files_at(OUT):
		DirAccess.remove_absolute(OUT.path_join(file))
	root.size = size
	var scene: Node = load("res://src/game/scenes/table/table.tscn").instantiate()
	root.add_child(scene)
	scene.initialize(scene._default_data())
	await create_timer(0.8, true, false, true).timeout
	var view: Dictionary = scene.demo_view.data.duplicate(true)
	# Own move: three cards on top of the opponent's packet, then the turn passes on.
	var mine: Dictionary = view.duplicate(true)
	mine["hand"] = [34, 38, 43, 48]
	mine["seats"][0]["cards"] = 4
	mine["deal"]["last"] = 0
	mine["deal"]["actor"] = 1
	mine["deal"]["pile"] = 14
	mine["deal"]["packets"] = [5, 3, 3, 3]
	await _record(scene, "mine", mine, [{"t": "play", "seat": 0, "count": 3, "cards": [8, 17, 27], "rank": 11},
		{"t": "turn", "seat": 0, "to": 1}])
	# Opponent's move: two cards off their stack.
	var theirs: Dictionary = mine.duplicate(true)
	theirs["seats"][1]["cards"] = 3
	theirs["deal"]["last"] = 1
	theirs["deal"]["actor"] = 2
	theirs["deal"]["pile"] = 16
	theirs["deal"]["packet"] = 2
	theirs["deal"]["packets"] = [5, 3, 3, 3, 2]
	await _record(scene, "theirs", theirs, [{"t": "play", "seat": 1, "count": 2, "rank": 11},
		{"t": "turn", "seat": 1, "to": 2}])
	# Own opening move: the rank picker stands in the packet's place until the cards leave the hand.
	var opening: Dictionary = view.duplicate(true)
	opening["deal"]["phase"] = "open"
	opening["deal"]["actor"] = 0
	opening["deal"]["claim"] = -1
	opening["deal"]["packet"] = 0
	opening["deal"]["pile"] = 0
	opening["deal"]["packets"] = []
	scene.match_events.ev_view.emit(opening, [])
	await create_timer(0.5, true, false, true).timeout
	var opened: Dictionary = mine.duplicate(true)
	opened["deal"]["pile"] = 3
	opened["deal"]["packets"] = [3]
	await _record(scene, "opening", opened, [{"t": "play", "seat": 0, "count": 3, "cards": [8, 17, 27], "rank": 11},
		{"t": "turn", "seat": 0, "to": 1}])
	var file := FileAccess.open(OUT.path_join("frames.log"), FileAccess.WRITE)
	file.store_string("\n".join(_log) + "\n")
	file.close()
	print("frames: %s (%d lines)" % [ProjectSettings.globalize_path(OUT), _log.size()])
	scene.deinit()
	quit()


func _record(scene: Node, step: String, view: Dictionary, events: Array) -> void:
	scene.match_events.ev_view.emit(view, events)
	var frame := 0
	var calm := 0
	# Until the replay is done and a few quiet frames have passed.
	while calm < 20 and frame < 600:
		await RenderingServer.frame_post_draw
		_log.append("%s %03d busy=%s %s" % [step, frame, scene.get("_busy"), _cloth(scene)])
		if frame % _every == 0:
			root.get_texture().get_image().save_png(OUT.path_join("%s-%03d.png" % [step, frame]))
		calm = 0 if scene.get("_busy") else calm + 1
		frame += 1


func _cloth(scene: Node) -> String:
	var trick: Node = scene.trick
	var backs := 0
	var alpha := 0.0
	if (trick.backs as Control).is_visible_in_tree():
		for back in trick.backs.get_children():
			if (back as Control).visible:
				backs += 1
				alpha += (back as Control).modulate.a
	var air := 0
	var air_alpha := 0.0
	var stack := 0
	for node in scene.motion.get_children() + trick.stack_layer.get_children():
		var control := node as Control
		if control == null or not control.visible:
			continue
		var card := control.get_node_or_null("Card") as Control
		if control.has_meta("stack_flight"):
			stack += 1
		elif control.has_meta("packet_flight"):
			air += 1
			air_alpha += card.modulate.a if card != null else 1.0
	var hand_alpha: Array[String] = []
	for card in scene.hand.fan.get_children():
		hand_alpha.append("%.1f" % (card as Control).modulate.a)
	return "backs=%d backs_a=%.2f air=%d air_a=%.2f stack=%d pile=%d hand=[%s]" % [backs, alpha, air, air_alpha,
		stack, int(trick.pile_view.card_count), ",".join(hand_alpha)]
