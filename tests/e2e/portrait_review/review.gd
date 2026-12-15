extends "res://tests/e2e/club_table_review.gd"

## Offline A/B comparison, no changes to the shipped table.
var _round_seats := false


func _run() -> void:
	_out = "res://build/ux-step5-portraits"
	DirAccess.make_dir_recursive_absolute(_out)
	var demo: Dictionary = (load("res://src/game/scenes/table/demo_view.tres") as TableView).data
	for dimensions in [Vector2i(390, 844), Vector2i(1280, 800)]:
		root.size = dimensions
		for players in PLAYERS:
			var view := _with_seats(demo, players)
			for rounded in [false, true]:
				_round_seats = rounded
				var tag := "%s-%dp-%dx%d" % ["round" if rounded else "arch", players, dimensions.x, dimensions.y]
				await _state(view, tag, "base", func(_t: Node) -> void: pass)
				var edge := view.duplicate(true)
				edge["deal"]["actor"] = players - 1
				edge["deal"]["last"] = players - 2
				await _state(edge, tag, "edge", func(_t: Node) -> void: pass)
	quit()


func _open(view: Dictionary) -> Node:
	var scene: Node = load("res://src/game/scenes/table/table.tscn").instantiate()
	scene.demo_view = TableView.new()
	scene.demo_view.data = view.duplicate(true)
	# Both versions use the same back; only the portraits differ.
	scene.deck_backs = scene.deck_backs.duplicate()
	scene.deck_backs.backs.assign([scene.deck_backs.backs[0]])
	if _round_seats:
		scene.seat_scene = load("res://tests/e2e/portrait_review/round_seat.tscn")
	root.add_child(scene)
	scene.initialize(scene._default_data())
	await create_timer(0.6).timeout
	return scene
