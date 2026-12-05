extends TestCase

func _open() -> Node:
	var viewport := SubViewport.new()
	viewport.size = Vector2i(720, 1560)
	tree.root.add_child(viewport)
	var scene: Node = load("res://src/game/scenes/table/table.tscn").instantiate()
	viewport.add_child(scene)
	scene.initialize(scene._default_data())
	for i in 8:
		await tree.process_frame
	return scene

func _close(scene: Node) -> void:
	scene.deinit()
	scene.get_parent().queue_free()
	await tree.process_frame

func _point(hand: HandView, index: int) -> Vector2:
	var card := hand.fan.get_child(index) as CardFace
	return card.corner_suit.global_position + card.corner_suit.size * 0.5

func _mouse(viewport: Viewport, point: Vector2, pressed: bool) -> void:
	var event := InputEventMouseButton.new()
	event.button_index = MOUSE_BUTTON_LEFT
	event.pressed = pressed
	event.position = point
	viewport.push_input(event, true)

func test_mouse_press_swipe_reverse_and_release() -> void:
	var scene := await _open()
	var hand := scene.hand as HandView
	var viewport := scene.get_parent() as Viewport
	var first := _point(hand, 0)
	var last := _point(hand, 6)
	_mouse(viewport, first, true)
	expect_eq(hand.selected().size(), 1, "mouse down selects immediately, before release or a timer")
	var drag := InputEventMouseMotion.new()
	drag.button_mask = MOUSE_BUTTON_MASK_LEFT
	drag.position = last
	viewport.push_input(drag, true)
	expect_eq(hand.selected().size(), 7, "one fast motion selects every crossed card")
	drag.position = first
	viewport.push_input(drag, true)
	expect_eq(hand.selected().size(), 7, "reversing within the gesture does not toggle cards twice")
	_mouse(viewport, first, false)
	expect_eq(hand.selected().size(), 7, "release does not undo the first card")
	_mouse(viewport, last, true)
	expect_eq(hand.selected().size(), 6, "press on selected card erases immediately")
	drag.position = first
	viewport.push_input(drag, true)
	_mouse(viewport, first, false)
	expect(hand.selected().is_empty(), "reverse swipe erases every selected card")
	await _close(scene)

func test_touch_swipe_ignores_second_finger() -> void:
	var scene := await _open()
	var hand := scene.hand as HandView
	var viewport := scene.get_parent() as Viewport
	var touch := InputEventScreenTouch.new()
	touch.index = 2
	touch.pressed = true
	touch.position = _point(hand, 0)
	viewport.push_input(touch, true)
	expect_eq(hand.selected().size(), 1, "touch down selects immediately")
	var other := InputEventScreenTouch.new()
	other.index = 3
	other.position = _point(hand, 6)
	other.pressed = false
	viewport.push_input(other, true)
	var drag := InputEventScreenDrag.new()
	drag.index = 2
	drag.position = _point(hand, 6)
	viewport.push_input(drag, true)
	expect_eq(hand.selected().size(), 7, "another finger releasing does not interrupt the swipe")
	touch.pressed = false
	touch.position = drag.position
	viewport.push_input(touch, true)
	expect_eq(hand.selected().size(), 7, "touch release keeps selection")
	await _close(scene)

func test_preselection_survives_turn_but_cannot_submit_early() -> void:
	var scene := await _open()
	var view: Dictionary = scene.demo_view.data.duplicate(true)
	view["deal"]["actor"] = 1
	scene.match_events.ev_view.emit(view.duplicate(true), [{"t": "turn", "seat": 0, "to": 1}])
	var hand := scene.hand as HandView
	var viewport := scene.get_parent() as Viewport
	var point := _point(hand, 0)
	_mouse(viewport, point, true)
	_mouse(viewport, point, false)
	expect_eq(hand.selected(), [8], "cards can be prepared during another player's turn")
	var sent: Array = []
	var capture := func(op: int, _payload: Dictionary) -> void: sent.append(op)
	scene.match_events.ev_intent.connect(capture)
	scene.call("_submit_play")
	expect(sent.is_empty(), "preselection never authorizes an early play")
	await tree.create_timer(0.7).timeout
	expect_eq(hand.selected(), [8], "selection survives the opponent turn animation")
	view["deal"]["actor"] = 0
	view["deal"]["packet"] = 2
	scene.match_events.ev_view.emit(view.duplicate(true), [])
	expect_eq(hand.selected(), [8], "turn and packet changes retain prepared cards")
	expect(not scene.transfer_button.disabled, "prepared cards are ready on my turn")
	view["deal"]["round"] += 1
	view["deal"]["phase"] = "open"
	view["deal"]["actor"] = 1
	scene.match_events.ev_view.emit(view, [])
	expect(hand.selected().is_empty(), "new round resets the previous plan")
	_mouse(viewport, _point(hand, 0), true)
	_mouse(viewport, _point(hand, 0), false)
	expect_eq(hand.selected(), [8], "preselection is available from the new round's opening")
	scene.match_events.ev_intent.disconnect(capture)
	await _close(scene)
