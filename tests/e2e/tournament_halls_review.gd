extends SceneTree

## Tables of the six tournaments in one and the same game state, offline:
## godot --path . --script res://tests/e2e/tournament_halls_review.gd
## → build/tournament-halls/<fee>-<w>x<h>.png and all six side by side `sheet-<w>x<h>.png`
## (rows: 0, 100, 500 / 2500, 10000, 50000; ~10 s per size, opens a window).
## Optional `-- --sizes=390x844 --out=<dir>`; `--cloth=blue|wine` = with an equipped personal cloth,
## `--final` = the second deal: four players, two eliminated on the bench (`--watch` = I am one of them). Copies with different sizes may run side by side.
const COLUMNS := 3
const GAP := 12

var _out := "res://build/tournament-halls"
var _sizes: Array[Vector2i] = [Vector2i(390, 844), Vector2i(1920, 1080)]
var _cloth := ""
var _deal_no := 1
var _watch := false


func _initialize() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):
			_out = arg.trim_prefix("--out=")
		elif arg.begins_with("--cloth="):
			_cloth = "cloth:" + arg.trim_prefix("--cloth=")
		elif arg == "--final":
			_deal_no = 2
		elif arg == "--watch":
			_watch = true
		elif arg.begins_with("--sizes="):
			_sizes.clear()
			for item in arg.trim_prefix("--sizes=").split(","):
				var wh := item.split("x")
				_sizes.append(Vector2i(int(wh[0]), int(wh[1])))
	_run.call_deferred()


func _run() -> void:
	DirAccess.make_dir_recursive_absolute(_out)
	for dimensions in _sizes:
		root.size = dimensions
		var shots: Array[Image] = []
		for fee: int in [0, 100, 500, 2500, 10000, 50000]:
			var shot := await _shot(fee)
			shot.save_png("%s/%d-%dx%d.png" % [_out, fee, dimensions.x, dimensions.y])
			shots.append(shot)
		_sheet(shots).save_png("%s/sheet-%dx%d.png" % [_out, dimensions.x, dimensions.y])
	quit()


func _shot(fee: int) -> Image:
	var scene: Node = load("res://src/game/scenes/table/table.tscn").instantiate()
	var view: Dictionary = scene.demo_view.data.duplicate(true)
	while view["seats"].size() < 6:
		var seat: Dictionary = view["seats"][1].duplicate(true)
		seat["seat"] = view["seats"].size()
		seat["avatar"] = view["seats"].size() + 1
		seat["name"] = "Игрок %d" % (view["seats"].size() + 1)
		view["seats"].append(seat)
	if _deal_no == 2:
		for i: int in [0 if _watch else 2, 4]:
			view["seats"][i].merge({"alive": false, "cards": 0, "minus": [], "out": false}, true)
		if _watch:
			view["hand"] = []
			view["deal"]["actor"] = 1
	view.merge({"kind": "public", "mode": "series", "fee": fee, "deal_no": _deal_no}, true)
	scene.demo_view = TableView.new()
	scene.demo_view.data = view
	scene.profile = scene.profile.duplicate(true)
	scene.profile.season_pass = {"equipped": {"back": "back:deco", "cloth": _cloth}}
	root.add_child(scene)
	scene.initialize(scene._default_data())
	await create_timer(0.9).timeout
	scene.watch_dialog.hide()
	await RenderingServer.frame_post_draw
	var image := root.get_texture().get_image()
	image.convert(Image.FORMAT_RGB8)
	scene.deinit()
	scene.queue_free()
	await process_frame
	return image


func _sheet(shots: Array[Image]) -> Image:
	var cell := shots[0].get_size()
	var rows := ceili(float(shots.size()) / COLUMNS)
	var sheet := Image.create_empty(cell.x * COLUMNS + GAP * (COLUMNS - 1), cell.y * rows + GAP * (rows - 1), false, Image.FORMAT_RGB8)
	for i in shots.size():
		sheet.blit_rect(shots[i], Rect2i(Vector2i.ZERO, cell), Vector2i(i % COLUMNS, i / COLUMNS) * (cell + Vector2i(GAP, GAP)))
	return sheet
