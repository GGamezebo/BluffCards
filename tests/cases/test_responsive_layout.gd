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

func test_table_turn_plate_preserves_time_and_chamfers() -> void:
	var scene := await _open("table")
	var plate := scene.turn_plate as PanelContainer
	var timer := scene.turn_seconds as Label
	var glow := scene.turn_glow as TurnGlow
	var rim := plate.get_theme_stylebox("panel") as StyleBoxFlat
	expect_eq(glow.corner_steps, rim.corner_detail, "timer follows the plate corners")
	expect_eq(glow.corner_steps, 1, "turn plate has straight cuts")
	expect(is_equal_approx(glow.inset, -rim.border_width_top * 0.5), "timer runs through the rim centre")
	expect(is_equal_approx(glow.corner_top, rim.corner_radius_top_left + glow.inset), "timer turns at the chamfer")
	var view: Dictionary = scene.demo_view.data.duplicate(true)
	view["deal"]["actor"] = 1
	view["seats"][1]["name"] = "Очень длинное имя соперника"
	scene.match_events.ev_view.emit(view, [])
	await _settle()
	expect(plate.size.is_equal_approx(glow.size), "long names cannot push the plate beyond its timer")
	expect(timer.is_visible_in_tree() and timer.text.ends_with(" с"), "seconds remain visible next to a long name")
	expect(plate.get_global_rect().encloses(timer.get_global_rect()), "seconds stay inside the rim")
	var untimed := view.duplicate(true)
	untimed["deal"]["turn_total"] = 0
	untimed["deal"]["turn_left"] = 0
	scene.match_events.ev_view.emit(untimed, [])
	await _settle()
	expect(not timer.visible, "no leftover seconds on an untimed turn")
	await _close(scene)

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

func test_account_actions_clear_the_dock() -> void:
	var scene := await _open("lobby")
	var account := scene.account_window as AccountWindow
	scene.window_stack.open_stacked_window(account)
	expect(not scene.app_bar.visible, "the profile has its own header, no second bar")
	expect_eq(account.balance_label.text, Cards.chips(scene.profile.balance), "the balance is in the profile header")
	for height in [1280, 1558, 1280]:
		scene.get_parent().size = Vector2i(720, height)
		await _settle()
		expect(account.get_global_rect().encloses(account.delete_button.get_global_rect()), "last action clears navigation")
		expect(account.lesson_button.size.y >= 80.0, "lesson retains its touch target")
	var veteran := PlayerProfile.new()
	veteran.apply({"level":90, "level_xp":1075, "level_xp_need":1075, "level_prestige_need":50,
		"level_items":[{"level":15, "kind":"title", "id":"virtuoso"}]})
	account.setup(veteran)
	await _settle()
	for button: Button in [account.google_button, account.apple_button, account.telegram_button, account.delete_button]:
		expect(account.get_global_rect().encloses(button.get_global_rect()), "all actions fit with title and prestige")
	for size in [Vector2i(720, 1280), Vector2i(720, 1558), Vector2i(2048, 1280)]:
		scene.get_parent().size = size
		for name in ["Я", "Маша", "Николай", "Александра Великая", "Непобедимый Шулер"]:
			veteran.display_name = name
			account.setup(veteran)
			await _settle()
			var words := account.name_label.get_global_rect()
			expect(not words.intersects(account.rename_button.get_global_rect()), "%s leaves the pencil alone" % name)
			expect(account.stage.get_global_rect().encloses(account.rename_button.get_global_rect()), "%s keeps the pencil on screen" % name)
			expect(account.name_label.get_line_count() <= 2, "%s takes two lines at most" % name)
	scene.window_stack.close_stacked_window()
	await _settle()
	expect(scene.app_bar.visible, "back home the bar returns")
	await _close(scene)


func test_lobby_navigation_survives_layout_changes() -> void:
	var scene := await _open("lobby")
	var dock := scene.get_node("Column/Frame/Dock") as BoxContainer
	dock.get_node("Friends").pressed.emit()
	for dimensions in [Vector2i(1400, 1280), Vector2i(2048, 1280), Vector2i(720, 1560)]:
		scene.get_parent().size = dimensions
		await _settle()
		expect(scene.friends_window.visible, "resize preserves current lobby destination")
		expect((dock.get_node("Friends") as Button).button_pressed, "active navigation remains highlighted")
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
		dock.get_node("Friends").pressed.emit()
	await _close(scene)
