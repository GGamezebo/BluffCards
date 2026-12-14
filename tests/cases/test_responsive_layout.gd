extends TestCase

func _settle() -> void:
	for i in 8:
		await tree.process_frame

func _open(kind: String) -> Node:
	var viewport := SubViewport.new()
	viewport.size = Vector2i(720, 1280)
	tree.root.add_child(viewport)
	var scene: Node = load("res://src/game/scenes/%s/%s.tscn" % [kind, kind]).instantiate()
	viewport.add_child(scene)
	scene.initialize(scene._default_data())
	await _settle()
	return scene

func _close(scene: Node) -> void:
	scene.deinit()
	scene.get_parent().queue_free()
	await tree.process_frame

func test_resizing_preserves_selected_cards_and_dialog() -> void:
	var scene := await _open("table")
	var hand := scene.hand as HandView
	var first := hand.fan.get_child(0) as CardFace
	first.button_pressed = true
	var selected := hand.selected()
	scene.history_dialog.open_dialog("История ходов")
	for dimensions in [Vector2i(1440, 1280), Vector2i(1600, 1280), Vector2i(2048, 1280), Vector2i(2880, 1280), Vector2i(720, 1280)]:
		scene.get_parent().size = dimensions
		await _settle()
		expect_eq(hand.selected(), selected, "resize preserves card selection")
		expect_eq(hand.fan.get_child(0), first, "resize keeps card instances and focus targets")
		expect(scene.history_dialog.visible, "resize keeps the foreground dialog open")
		expect(not scene.transfer_button.disabled, "selected move remains available")
		var main := scene.get_node("Layout/Main") as Control
		var viewport_rect := Rect2(Vector2.ZERO, Vector2(dimensions))
		expect(viewport_rect.encloses(main.get_global_rect()), "stage fits the canvas")
		if scene.side_left.visible:
			expect(viewport_rect.encloses(scene.side_left.get_global_rect()), "history fits the canvas")
			expect(viewport_rect.encloses(scene.side_right.get_global_rect()), "all reaction buttons fit the canvas")
			expect(scene.side_left.get_global_rect().end.x <= main.global_position.x, "history does not overlap the stage")
			expect(scene.side_right.global_position.x >= main.get_global_rect().end.x, "reactions do not overlap the stage")
		else:
			expect(scene.menu_button.is_visible_in_tree(), "compact history remains accessible through menu")
	await _close(scene)

func test_lobby_navigation_survives_layout_changes() -> void:
	var scene := await _open("lobby")
	var dock := scene.get_node("Column/Frame/Dock") as BoxContainer
	dock.get_child(1).pressed.emit()
	for dimensions in [Vector2i(1400, 1280), Vector2i(2048, 1280), Vector2i(720, 1560)]:
		scene.get_parent().size = dimensions
		await _settle()
		expect(scene.friends_window.visible, "resize preserves current lobby destination")
		expect((dock.get_child(1) as Button).button_pressed, "active navigation remains highlighted")
		var frame := scene.get_node("Column/Frame") as Control
		var windows := scene.get_node("Column/Frame/Windows") as Control
		expect(frame.get_global_rect().encloses(dock.get_global_rect()), "navigation fits frame")
		expect(not dock.get_global_rect().intersects(windows.get_global_rect()), "navigation does not cover content")
		dock.get_child(0).pressed.emit()
		await _settle()
		var hero := scene.get_node("Column/Frame/Windows/Home/Scroll/Box/Hero") as Control
		var play := scene.home_window.quick_cards[0] as Control
		expect(not hero.get_global_rect().intersects(play.get_global_rect()), "play action is separate from illustration")
		expect(windows.get_global_rect().encloses(play.get_global_rect()), "play action is visible without scrolling")
		dock.get_child(1).pressed.emit()
	await _close(scene)
