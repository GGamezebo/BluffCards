extends TestCase


func test_shared_result_and_refresh() -> void:
	var viewport := SubViewport.new()
	viewport.size = Vector2i(720, 1280)
	tree.root.add_child(viewport)
	var scene: Node = load("res://src/game/scenes/result/result.tscn").instantiate()
	var data: Dictionary = scene.demo_view.data.duplicate(true)
	for i in [4, 5]:
		data.seats.append({"seat":i, "avatar":i, "name":"Александр %d" % i})
	data.result = {"place":1, "placements":[[0,1,2,3,4,5]], "coins":15, "final":true}
	scene.demo_view = TableView.new()
	scene.demo_view.data = data
	viewport.add_child(scene)
	var heard := []
	scene.sfx.ev_played.connect(func(cue: SfxCue, _step: int) -> void: heard.append(cue))
	scene.initialize(scene._default_data())
	await tree.create_timer(0.32).timeout
	expect(scene.halo.modulate.a > 0.4, "the winner's halo rises")
	var arrival: Tween = scene._arrival
	scene.match_events.ev_view.emit(data, [])
	expect(scene._arrival == arrival, "refresh keeps the original animation")
	await tree.create_timer(0.8).timeout
	expect_eq(heard.count(scene.win_cue), 1, "one victory sound")
	expect_eq(heard.count(scene.payout_cue), 1, "one payout")
	expect_eq(scene.winner_faces.get_child_count(), 6, "all shared winners")
	expect_eq(scene.winner_names.text, "Общая победа", "shared title")
	var line := scene.places_box.get_child(0) as ListLine
	expect(line.caption_label.size.x > 0 and line.value_label.get_line_count() > 1, "the rank stays next to wrapped names")
	expect(scene.places_box.size.x <= 664.0, "no horizontal overflow")
	expect(not scene.again_button.disabled and not scene.home_button.disabled, "actions available")
	scene.deinit()
	viewport.queue_free()
	await tree.process_frame
