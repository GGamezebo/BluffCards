extends SceneTree

## Reactions at the table, frame by frame (plan .claude/plans/table-reactions):
## godot --path . --script res://tests/e2e/reaction_fx_review.gd → build/reaction-fx/<case>-<w>x<h>-<ms>.png
## (opens a window; no server). Each case sends one server echo of a reaction on the demo table (me = 0)
## and shoots it at the moments of `FRAMES_MS`. Options after `--`:
##   --out=<dir>                 write elsewhere
##   --sizes=390x844,1920x1080   window sizes
##   --cases=own_emoji,throw_in  only these cases
##   --slow=<k>                  play k times slower (the frame moments stretch with it)
## Cases: own_emoji, own_phrase, opp_emoji, opp_phrase, throw_out (me → seat 2), throw_in (seat 3 → me),
## throw_side (seat 1 → seat 3), one per throw kind throw_<id>.
const SIZES: Array[Vector2i] = [Vector2i(390, 844), Vector2i(1920, 1080)]
const FRAMES_MS: Array[int] = [80, 200, 420, 700, 1100, 1900, 2400]

var _out := "res://build/reaction-fx"
var _sizes: Array[Vector2i] = SIZES.duplicate()
var _only: PackedStringArray = []
var _slow: float = 1.0


func _initialize() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):
			_out = arg.trim_prefix("--out=")
		elif arg.begins_with("--cases="):
			_only = arg.trim_prefix("--cases=").split(",")
		elif arg.begins_with("--slow="):
			_slow = maxf(1.0, float(arg.trim_prefix("--slow=")))
		elif arg.begins_with("--sizes="):
			_sizes.clear()
			for item in arg.trim_prefix("--sizes=").split(","):
				var wh := item.split("x")
				_sizes.append(Vector2i(int(wh[0]), int(wh[1])))
	_run.call_deferred()


func _cases() -> Array:
	var out: Array = [
		["own_emoji", {"seat": 0, "kind": "emoji", "id": 0, "target": -1}],
		["own_phrase", {"seat": 0, "kind": "phrase", "id": 2, "target": -1}],
		["opp_emoji", {"seat": 2, "kind": "emoji", "id": 2, "target": -1}],
		["opp_phrase", {"seat": 1, "kind": "phrase", "id": 4, "target": -1}],
		["throw_out", {"seat": 0, "kind": "throw", "id": 0, "target": 2}],
		["throw_in", {"seat": 3, "kind": "throw", "id": 2, "target": 0}],
		["throw_side", {"seat": 1, "kind": "throw", "id": 4, "target": 3}],
	]
	for id in MatchOps.THROW_COUNT + 1:
		out.append(["throw_%d" % id, {"seat": 0, "kind": "throw", "id": id, "target": 2}])
	return out


func _run() -> void:
	DirAccess.make_dir_recursive_absolute(_out)
	Engine.time_scale = 1.0 / _slow
	var demo: Dictionary = (load("res://src/game/scenes/table/demo_view.tres") as TableView).data
	for dimensions in _sizes:
		root.size = dimensions
		for case: Array in _cases():
			if not _only.is_empty() and not _only.has(case[0]):
				continue
			var scene := await _open(demo)
			scene.match_events.ev_reaction.emit(case[1])
			var at := 0
			for ms in FRAMES_MS:
				await create_timer((ms - at) / 1000.0 * _slow, true, false, true).timeout
				at = ms
				await _shot("%s-%dx%d-%04d" % [case[0], dimensions.x, dimensions.y, ms])
			await _close(scene)
	Engine.time_scale = 1.0
	quit()


func _open(view: Dictionary) -> Node:
	var scene: Node = load("res://src/game/scenes/table/table.tscn").instantiate()
	scene.demo_view = TableView.new()
	scene.demo_view.data = view.duplicate(true)
	root.add_child(scene)
	scene.initialize(scene._default_data())
	await create_timer(0.6 * _slow, true, false, true).timeout
	return scene


func _close(scene: Node) -> void:
	scene.deinit()
	scene.queue_free()
	await process_frame


func _shot(label: String) -> void:
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("%s/%s.png" % [_out, label])
