extends SceneTree

## The hand's fan from one card to 39, for tuning `hand_fan.tres`: every hand on the club table of 4,
## cropped to the hand frame. No server; opens a window.
##   godot --path . --script res://tests/e2e/hand_fan_review.gd -- --out=<dir> --sizes=390x844,1280x800
## → <dir>/<WxH>-<hand>.png (`build/hand-fan/` by default).

## Cards per rank from «2» up: one column per number.
const HANDS := {
	"01-one": [1],
	"02-three": [1, 1, 1],
	"03-five": [1, 1, 1, 1, 1],
	"04-pairs": [1, 2, 1, 1, 2, 1],
	"05-ten": [1, 1, 1, 1, 1, 1, 1, 1, 1, 1],
	"06-thirteen": [1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1],
	"07-threes": [1, 3, 2, 1, 2, 3, 1],
	"08-two-deep": [4, 3],
	"09-thirteen-pairs": [2, 1, 2, 2, 1, 2, 2, 1, 2, 1, 2, 2, 1],
	"10-all": [3, 3, 3, 3, 3, 3, 3, 3, 3, 3, 3, 3, 3],
}

var _out := "res://build/hand-fan"
var _sizes: Array[Vector2i] = [Vector2i(390, 844), Vector2i(1280, 800)]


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
		var scene: Node = load("res://src/game/scenes/table/table.tscn").instantiate()
		root.add_child(scene)
		scene.initialize(scene._default_data())
		await create_timer(0.8).timeout
		for hand: String in HANDS:
			var view := demo.duplicate(true)
			view["hand"] = _cards(HANDS[hand])
			scene.match_events.ev_view.emit(view, [])
			await create_timer(0.3).timeout
			# A chosen card shows the lift.
			scene.hand.setup(view["hand"], true, [view["hand"][view["hand"].size() / 2]] as Array[int])
			await create_timer(0.3).timeout
			await _shot("%dx%d-%s" % [dimensions.x, dimensions.y, hand], scene.hand_area)
		scene.deinit()
		scene.queue_free()
		await process_frame
	quit()


func _cards(columns: Array) -> Array:
	var cards: Array = []
	for rank in columns.size():
		for suit in columns[rank]:
			cards.append(rank * 4 + (suit + rank) % 4)
	cards.sort()
	return cards


func _shot(label: String, area: Control) -> void:
	await RenderingServer.frame_post_draw
	var image := root.get_texture().get_image()
	var rect := root.get_final_transform() * area.get_global_rect().grow(20.0)
	image.get_region(Rect2i(rect).intersection(Rect2i(Vector2i.ZERO, image.get_size()))).save_png("%s/%s.png" % [_out, label])
