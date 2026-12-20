extends TestCase

func test_ivory_only_marks_chosen_cards_and_clears() -> void:
	var scene := await _open()
	var cards := (scene.hand as HandView).fan.get_children()
	var first := cards[0] as CardFace
	var second := cards[1] as CardFace
	var original := first.center_suit.self_modulate
	first.set_selected(true)
	await tree.create_timer(0.22).timeout
	expect(first.paper.material != null and first.paper.material == first.ivory and first.selected_frame.visible, "selected card has ivory paper")
	expect(first.corner_suit.self_modulate == original and first.center_suit.self_modulate == original, "selection preserves both suit colours")
	expect(second.paper.material == null, "neighbour stays plain")
	first.set_selected(false)
	await tree.create_timer(0.22).timeout
	expect(first.paper.material == null and not first.selected_frame.visible, "ivory clears")
	expect_eq(first.corner_suit.self_modulate, original, "original ink returns")
	await _close(scene)

func test_pending_move_reports_wait_and_recovers_on_error_or_reply() -> void:
	var scene := await _open()
	var view: Dictionary = scene.demo_view.data.duplicate(true)
	scene._on_pick(0)
	expect_eq(scene.turn_label.text, "Отправляем…", "checking acknowledges the tap immediately")
	expect(not scene.turn_seconds.visible, "pending is not a countdown to another action")
	expect(scene._wait_pulse != null, "hourglass shows ongoing work")
	await tree.create_timer(0.8).timeout
	expect_eq(scene.turn_label.text, "Отправляем…", "delayed reply keeps waiting visible")
	expect(scene.turn_hourglass.modulate.a < 1.0, "waiting indicator animates")
	scene._process(3.0)
	expect_eq(scene.turn_label.text, "Ждём ответа…", "a slow response is distinct from disconnection")
	scene.match_events.ev_error.emit("invalid_move")
	expect_eq(scene.turn_label.text, "Ваш ход", "rejected check returns control")
	expect(scene.trick.check_light.visible and scene.turn_seconds.visible, "error restores available actions and time")
	expect_eq(scene.turn_hourglass.modulate.a, 1.0, "error resets the hourglass")
	scene._selected.assign([view["hand"][0]])
	scene._submit_play()
	expect_eq(scene.turn_label.text, "Отправляем…", "transfer uses the same waiting state")
	view["deal"]["actor"] = 1
	scene.match_events.ev_view.emit(view.duplicate(true), [])
	expect(scene.turn_label.text.begins_with("Ходит "), "reply changes waiting to the opponent's turn")
	expect(scene._wait_pulse == null, "reply stops the waiting pulse")
	view["deal"]["actor"] = 0
	view["deal"]["phase"] = "open"
	scene.match_events.ev_view.emit(view.duplicate(true), [])
	scene._selected.assign([view["hand"][0]])
	scene._claim = 5
	scene._render()
	scene._submit_play()
	expect(scene.picker._buttons[5].button_pressed, "submitted rank remains marked")
	expect(not scene.hand.selected().is_empty(), "submitted cards remain marked")
	expect(scene.turn_plate.visible and not scene.declare_button.visible, "opening move also displays the waiting plate")
	for button in scene.picker._buttons:
		expect(button.disabled, "pending opening cannot change its claim")
	scene.match_events.ev_error.emit("invalid_move")
	expect_eq(scene.turn_label.text, "Ваш ход", "opening rejection restores the turn")
	expect(not scene.picker._buttons[5].disabled, "opening rejection restores rank choice")
	await _close(scene)

func test_turn_pass_fades_old_caption_and_never_shows_network_wait() -> void:
	var scene := await _open()
	var view: Dictionary = scene.demo_view.data.duplicate(true)
	scene._selected.assign([view["hand"][0]])
	scene._submit_play()
	expect_eq(scene.turn_label.text, "Отправляем…", "a real pending move still says so")
	view["deal"]["actor"] = 1
	scene.match_events.ev_view.emit(view.duplicate(true), [{"t": "turn", "seat": 0, "to": 1}])
	var forbidden := ["…", "Ваш ход", "Отправляем…", "Ждём ответа…"]
	var seen := await _watch_replay(scene, func() -> Array[String]:
		var found: Array[String] = []
		var text: String = scene.turn_label.text
		if forbidden.has(text):
			found.append("caption '%s'" % text)
		if scene._wait_pulse != null or scene.turn_seconds.visible or scene.turn_hourglass.visible:
			found.append("pulse, seconds or clock")
		if text.is_empty():
			found.append("blank")
		return found)
	expect(not scene._busy, "the replay ends")
	var blank_seen: bool = seen.has("blank")
	seen.erase("blank")
	expect_eq(seen, [], "no ellipsis, stale turn, network wait or clock during the spark")
	expect(blank_seen, "the old caption is gone before the new one lands")
	expect(scene.turn_label.text.begins_with("Ходит "), "the new caption shows once the replay lands")
	expect_eq(scene.turn_label.modulate.a, 1.0, "the caption is fully visible again")
	await _close(scene)


func test_bot_name_keeps_its_look_while_the_replay_runs() -> void:
	var scene := await _open()
	var view: Dictionary = scene.demo_view.data.duplicate(true)
	view["deal"]["phase"] = "reply"
	view["deal"]["mandatory"] = true
	view["deal"]["actor"] = 1
	scene.match_events.ev_view.emit(view, [])
	await tree.process_frame
	expect(scene.turn_label.has_theme_font_size_override("font_size"), "a forced check shrinks the settled name")
	var settled_text: String = scene.turn_label.text
	scene._busy = true
	scene._busy_text = settled_text
	scene._render_plate()
	expect(scene.turn_label.has_theme_font_size_override("font_size"), "the name keeps its size while it fades")
	expect_eq(scene.turn_label.text_overrun_behavior, TextServer.OVERRUN_TRIM_ELLIPSIS, "the name keeps its trimming")
	expect_eq(scene.turn_label.theme_type_variation, &"NoirTurnWait", "the name keeps its look")
	expect(not scene.turn_hourglass.visible, "no clock while the old name fades")
	scene._busy = false
	await _close(scene)


func test_long_bot_name_does_not_jump_when_the_replay_hides_the_clock() -> void:
	var scene := await _open()
	var view: Dictionary = scene.demo_view.data.duplicate(true)
	view["seats"][1]["name"] = "Максимилиан Длинноимённый"
	view["deal"]["phase"] = "open"
	view["deal"]["actor"] = 1
	view["deal"]["turn_total"] = 20
	view["deal"]["turn_left"] = 15
	scene.match_events.ev_view.emit(view, [])
	await tree.process_frame
	await tree.process_frame
	expect(scene.turn_hourglass.visible and scene.turn_seconds.visible, "the opponent's clock shows before the replay")
	var name_rect: Rect2 = scene.turn_label.get_global_rect()
	var clock_rect: Rect2 = scene.turn_hourglass.get_global_rect()
	var seconds_rect: Rect2 = scene.turn_seconds.get_global_rect()
	var seconds_text: String = scene.turn_seconds.text
	scene._busy = true
	scene._busy_text = scene.turn_label.text
	scene._render_plate()
	scene._update_timer()
	await tree.process_frame
	await tree.process_frame
	expect_eq(scene.turn_label.get_global_rect(), name_rect, "the name keeps its geometry")
	expect_eq(scene.turn_hourglass.get_global_rect(), clock_rect, "the clock keeps its slot")
	expect_eq(scene.turn_seconds.get_global_rect(), seconds_rect, "the seconds keep their slot")
	expect_eq(scene.turn_seconds.text, seconds_text, "the seconds text is untouched")
	expect(scene.turn_hourglass.visible and scene.turn_hourglass.self_modulate.a == 0.0, "the clock is not visible")
	expect(scene.turn_seconds.visible and scene.turn_seconds.self_modulate.a == 0.0, "the seconds are not visible")
	scene._busy = false
	scene._busy_text = ""
	scene._render_plate()
	scene._update_timer()
	expect(scene.turn_hourglass.self_modulate.a == 1.0 and scene.turn_seconds.self_modulate.a == 1.0, "the clock is opaque again")
	await _close(scene)


func test_reveal_has_no_clock_during_and_after_the_animation() -> void:
	var scene := await _open()
	var view: Dictionary = scene.demo_view.data.duplicate(true)
	view["deal"]["phase"] = "reveal"
	view["deal"]["reveal"] = {"card": 21, "truth": false, "checker": 0, "loser": 1, "count": 11, "rank": 11}
	scene.match_events.ev_view.emit(view.duplicate(true), [{"t": "reveal", "seat": 0, "card": 21, "truth": false, "loser": 1, "count": 11, "rank": 11}])
	var seen := await _watch_replay(scene, func() -> Array[String]:
		var found: Array[String] = []
		if scene.turn_hourglass.visible:
			found.append("clock")
		return found)
	expect(not scene._busy, "the reveal replay ends")
	expect_eq(seen, [], "no clock while the check animates")
	expect_eq(scene.turn_label.text, "Вскрытие", "the settled reveal names itself")
	expect(not scene.turn_hourglass.visible, "no clock right after the replay")
	await tree.create_timer(2.0).timeout
	expect(not scene.turn_hourglass.visible and not scene.turn_seconds.visible, "the clock does not come back while the reveal stands")
	view["deal"]["phase"] = "open"
	view["deal"]["reveal"] = null
	view["deal"]["pile"] = 0
	view["deal"]["packet"] = 0
	view["deal"]["actor"] = 1
	scene.match_events.ev_view.emit(view, [])
	await tree.process_frame
	expect(scene.turn_hourglass.visible and scene.turn_label.text.begins_with("Ходит "), "the next turn brings the clock back")
	await _close(scene)


## Runs the pending replay to its end and returns the distinct problems `probe` reported on any frame
## it was still busy. The wait is bounded by time, not by a frame count.
func _watch_replay(scene: Node, probe: Callable) -> Array[String]:
	var found: Array[String] = []
	var start := Time.get_ticks_msec()
	while scene._busy and Time.get_ticks_msec() - start < 15000:
		await tree.process_frame
		if not scene._busy:
			break
		for problem in probe.call():
			if not found.has(problem):
				found.append(problem)
	return found


func test_reveal_plate_has_no_clock_and_fade_cancels_cleanly() -> void:
	var scene := await _open()
	scene._busy = true
	scene._move_pending = true
	scene._set_busy_label("Вскрытие")
	expect_eq(scene.turn_label.text, "Вскрытие", "the check shows its own caption while the card turns")
	expect(not scene.turn_hourglass.visible and not scene.turn_seconds.visible and scene._wait_pulse == null, "the reveal has no clock or wait pulse")
	scene._set_busy_label("")
	expect(scene.turn_label.text.is_empty(), "collecting clears the reveal caption")
	scene._fade_turn_label()
	await tree.create_timer(0.05).timeout
	scene._cancel_turn_fade()
	expect_eq(scene.turn_label.modulate.a, 1.0, "a cancelled fade restores the caption")
	scene._busy = false
	scene._move_pending = false
	scene._render_controls()
	expect_eq(scene.turn_label.text, "Ваш ход", "the settled view labels itself again")
	expect(scene.turn_hourglass.visible, "the clock returns with the settled view")
	await _close(scene)


func test_opening_light_follows_missing_choice() -> void:
	var scene := await _open()
	var view: Dictionary = scene.demo_view.data.duplicate(true)
	view["deal"]["phase"] = "open"
	view["deal"]["packet"] = 0
	scene.match_events.ev_view.emit(view, [])
	scene._selected.assign([view["hand"][0]])
	scene._render()
	expect(scene.turn_plate.visible and not scene.declare_button.visible, "no declaration without a rank")
	expect_eq(scene.action_light.target, 0.0, "no light behind an incomplete move")
	expect(is_equal_approx(scene.picker.scale.x, scene.picker.scale.y), "rank grid scales uniformly")
	expect(scene.trick.check_light.target > 0 and scene.hand_turn_light.target == 0, "only the picker needs attention")
	scene._claim = 5
	scene._render()
	expect(scene.declare_button.visible and scene.declare_button.text.ends_with(scene.turn_seconds.text), "declare keeps the countdown")
	expect_eq(scene.trick.check_light.target, 0.0, "rank choice removes the picker cue")
	expect(scene.action_light.target > 0.0, "a complete declaration lights its button")
	scene._selected.clear()
	scene._render()
	await tree.create_timer(0.35).timeout
	expect(not scene.action_light.visible, "clearing the choice fades the action light")
	expect(scene.hand_turn_light.visible and not scene.trick.check_light.visible, "reversing a fade restores the hand cue")
	await _close(scene)


func test_opening_cards_stay_visible_when_they_land() -> void:
	var scene := await _open()
	var view: Dictionary = scene.demo_view.data.duplicate(true)
	var cards: Array = [view["hand"][0], view["hand"][1]]
	view["deal"]["phase"] = "open"
	view["deal"]["packet"] = 0
	view["deal"]["pile"] = 0
	scene.match_events.ev_view.emit(view.duplicate(true), [])
	expect(scene.picker.visible, "the opening shows the rank picker")
	view["deal"]["phase"] = "reply"
	view["deal"]["packet"] = 2
	view["deal"]["pile"] = 2
	view["deal"]["actor"] = 1
	view["deal"]["last"] = 0
	view["hand"] = view["hand"].slice(2)
	scene.match_events.ev_view.emit(view, [{"t": "play", "seat": 0, "count": 2, "cards": cards, "rank": 5},
		{"t": "turn", "seat": 0, "to": 1}])
	var frames := 0
	var hidden := 0
	while scene._busy and frames < 6000:
		await tree.process_frame
		frames += 1
		# A card the flight has handed over lies on the cloth in plain sight.
		for back in scene.trick.backs.get_children():
			if back.modulate.a > 0.0 and not back.is_visible_in_tree():
				hidden += 1
	expect_eq(hidden, 0, "landed cards stay visible until the replay ends")
	expect(frames > 0 and not scene._busy, "the opening replay runs to its end")
	await _close(scene)


func test_portrait_light_follows_only_the_actor() -> void:
	var scene := await _open()
	var view: Dictionary = scene.demo_view.data.duplicate(true)
	for actor in [1, 2, 0]:
		view["deal"]["actor"] = actor
		scene.match_events.ev_view.emit(view.duplicate(true), [])
		await tree.create_timer(0.35).timeout
		for seat in scene._seat_nodes:
			var opponent: Node = scene._seat_nodes[seat]
			var light: TextureRect = opponent.actor_light
			expect_eq(light.visible, seat == actor, "only the current opponent has a halo")
			if light.visible:
				var center: Vector2 = opponent.portrait.get_global_rect().get_center()
				expect(light.get_global_rect().get_center().distance_to(center) < 1.0, "halo follows the portrait")
	await _close(scene)


func test_action_lights_match_across_card_counts() -> void:
	var scene := await _open()
	var view: Dictionary = scene.demo_view.data.duplicate(true)
	var packet := scene.trick.check_light as TextureRect
	var hand := scene.hand_turn_light as TextureRect
	var wide_packet := packet.size.x
	view["deal"]["packet"] = 1
	view["deal"]["packets"] = [3, 1]
	view["deal"]["pile"] = 4
	view["hand"] = [6, 7, 22, 28, 31]
	scene.match_events.ev_view.emit(view.duplicate(true), [])
	await tree.create_timer(0.35).timeout
	expect(packet.size.x < wide_packet, "one card casts a narrower light than three")
	expect(hand.size.x > packet.size.x, "the hand light follows its three columns")
	expect(packet.self_modulate.a > 0.0 and is_equal_approx(packet.self_modulate.a, hand.self_modulate.a), "check and transfer are equally bright")
	view["hand"] = [6]
	scene.match_events.ev_view.emit(view, [])
	await tree.process_frame
	expect(hand.size.is_equal_approx(packet.size), "single cards have the same light on either side")
	await _close(scene)


func test_action_cues_follow_available_moves_and_pending_intent() -> void:
	var scene := await _open()
	var view: Dictionary = scene.demo_view.data.duplicate(true)
	expect(scene.hand_turn_light.visible, "reply allows playing cards")
	expect(scene.trick.check_light.visible, "reply also allows checking")
	view["deal"]["mandatory"] = true
	scene.match_events.ev_view.emit(view.duplicate(true), [])
	expect_eq(scene.hand_turn_light.target, 0.0, "mandatory check starts fading the hand")
	expect(scene.hand.modulate.r < 1.0, "inactive cards are dimmed")
	await tree.create_timer(0.35).timeout
	expect(not scene.hand_turn_light.visible, "mandatory check must not invite a transfer")
	expect(scene.trick.check_light.visible, "mandatory check keeps the packet available")
	scene._on_pick(0)
	expect_eq(scene.trick.check_light.target, 0.0, "checking immediately starts fading the cue")
	for back in scene.trick.backs.get_children():
		expect(back.disabled, "pending check stops packet input before the server responds")
	view["deal"]["mandatory"] = false
	view["deal"]["actor"] = 1
	scene.match_events.ev_view.emit(view.duplicate(true), [])
	await tree.create_timer(0.35).timeout
	expect(not scene.hand_turn_light.visible and not scene.trick.check_light.visible, "opponent turn has no action cues")
	view["deal"]["actor"] = 0
	scene.match_events.ev_view.emit(view.duplicate(true), [])
	scene._selected.assign([view["hand"][0]])
	scene._render()
	expect(scene.transfer_button.visible, "selected cards expose transfer")
	expect(scene.action_light.target > 0.0, "a transfer lights the action button")
	expect(scene.transfer_button.text.ends_with(scene.turn_seconds.text), "transfer keeps the countdown")
	expect_eq(scene.hand_turn_light.target, 0.0, "selection supersedes the hand cue")
	expect(scene.trick.check_light.visible, "selection does not remove the check alternative")
	scene._submit_play()
	await tree.create_timer(0.35).timeout
	expect(not scene.action_light.visible, "pending transfer has no action light")
	expect(not scene.hand_turn_light.visible and not scene.trick.check_light.visible, "pending transfer removes both cues")
	for back in scene.trick.backs.get_children():
		expect(back.disabled, "pending transfer stops checking too")
	await _close(scene)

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
	return card.corner_suit.get_global_transform() * (card.corner_suit.size * 0.5)

func _mouse(viewport: Viewport, point: Vector2, pressed: bool) -> void:
	var event := InputEventMouseButton.new()
	event.button_index = MOUSE_BUTTON_LEFT
	event.pressed = pressed
	event.position = point
	viewport.push_input(event, true)

func test_dense_hand_swipe() -> void:
	var scene := await _open()
	var hand := scene.hand as HandView
	var viewport := scene.get_parent() as Viewport
	var view: Dictionary = scene.demo_view.data.duplicate(true)
	view["hand"] = range(52).filter(func(id: int) -> bool: return Cards.suit_of(id) != 3)
	scene.match_events.ev_view.emit(view, [])
	await tree.process_frame
	for face: CardFace in hand.fan.get_children():
		expect(face.center_suit.size.x > 0 and face.center_suit.size.y > 0, "stacked cards keep their large suit")
	_mouse(viewport, _point(hand, 18), true)
	expect_eq(hand.selected(), [24], "press selects the eight")
	var drag := InputEventMouseMotion.new()
	drag.button_mask = MOUSE_BUTTON_MASK_LEFT
	drag.position = _point(hand, 21)
	viewport.push_input(drag, true)
	_mouse(viewport, drag.position, false)
	expect_eq(hand.selected(), [24, 28], "swipe adds the nine and release keeps both cards")
	await _close(scene)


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

func _touch(viewport: Viewport, index: int, point: Vector2, pressed: bool, canceled: bool = false) -> void:
	var event := InputEventScreenTouch.new()
	event.index = index
	event.pressed = pressed
	event.canceled = canceled
	event.position = point
	viewport.push_input(event, true)


func _drag(viewport: Viewport, index: int, point: Vector2) -> void:
	var event := InputEventScreenDrag.new()
	event.index = index
	event.position = point
	viewport.push_input(event, true)


## A 39-card hand and a real border between two neighbouring cards on one horizontal line:
## `from` lies 0.4 px inside card `a`, `to` 0.4 px inside card `b`.
func _dense_border(scene: Node) -> Dictionary:
	var hand := scene.hand as HandView
	var view: Dictionary = scene.demo_view.data.duplicate(true)
	view["hand"] = range(52).filter(func(id: int) -> bool: return Cards.suit_of(id) != 3)
	scene.match_events.ev_view.emit(view, [])
	await tree.process_frame
	var y := _point(hand, 0).y
	var x := _point(hand, 0).x
	var last: CardFace = hand._card_at(Vector2(x, y))
	while x < _point(hand, 0).x + 600.0:
		x += 0.25
		var now: CardFace = hand._card_at(Vector2(x, y))
		if now != null and last != null and now != last:
			return {"a": last, "b": now, "from": Vector2(x - 0.4, y), "to": Vector2(x + 0.4, y)}
		last = now
	return {}


func test_touch_tremor_across_a_border_keeps_one_card() -> void:
	var scene := await _open()
	var hand := scene.hand as HandView
	var viewport := scene.get_parent() as Viewport
	var border := await _dense_border(scene)
	expect(not border.is_empty() and hand.fan.get_child_count() == 39, "39 cards have a border between neighbours")
	var slop := hand._swipe_slop()
	expect(slop >= 3.0 and slop <= 5.0 * viewport.get_visible_rect().size.x / 360.0, "radius is a few pixels, scaled to the viewport")
	var a := border["a"] as CardFace
	var b := border["b"] as CardFace
	_touch(viewport, 1, border["from"], true)
	expect_eq(hand.selected(), [a.card], "the first touch changes exactly one card at once")
	var wobble := minf(2.0, slop * 0.4)
	for i in 6:
		_drag(viewport, 1, border["to"] + Vector2(0, wobble if i % 2 == 0 else -wobble))
		_drag(viewport, 1, border["from"])
	expect_eq(hand.selected(), [a.card], "1-3 px of tremor over the border does not touch the neighbour")
	_touch(viewport, 1, border["from"], false)
	expect_eq(hand.selected(), [a.card], "release keeps the tapped card")
	# The same card, tapped again, goes back; tremor must not erase or add its neighbour.
	_touch(viewport, 1, border["to"], true)
	expect_eq(hand.selected(), [a.card, b.card], "a new tap on the neighbour adds it at once")
	_drag(viewport, 1, border["from"])
	expect_eq(hand.selected(), [a.card, b.card], "tremor in erase-free mode changes nothing")
	_touch(viewport, 1, border["to"], false)
	_touch(viewport, 1, border["to"], true)
	expect_eq(hand.selected(), [a.card], "press on a chosen card erases only it")
	_drag(viewport, 1, border["from"])
	expect_eq(hand.selected(), [a.card], "tremor while erasing does not erase the neighbour")
	_touch(viewport, 1, border["to"], false)
	await _close(scene)


func test_touch_swipe_after_tremor_covers_whole_segment_like_before() -> void:
	var scene := await _open()
	var hand := scene.hand as HandView
	var viewport := scene.get_parent() as Viewport
	var border := await _dense_border(scene)
	var slop := hand._swipe_slop()
	var far: Vector2 = border["from"] + Vector2(slop * 4.0 + 60.0, 0)
	# Control: the mouse is unchanged and sweeps the whole segment from the press.
	_mouse(viewport, border["from"], true)
	var motion := InputEventMouseMotion.new()
	motion.button_mask = MOUSE_BUTTON_MASK_LEFT
	motion.position = far
	viewport.push_input(motion, true)
	_mouse(viewport, far, false)
	var expected := hand.selected()
	expect(expected.size() >= 3 and expected.has((border["b"] as CardFace).card), "the control swipe crosses several cards")
	hand.clear_button.pressed.emit()
	# Touch: tremor first, then a real swipe; the segment is counted from the press point.
	_touch(viewport, 4, border["from"], true)
	_drag(viewport, 4, border["to"])
	_drag(viewport, 4, border["from"] + Vector2(slop * 0.9, 0))
	expect_eq(hand.selected().size(), 1, "movement inside the radius is still a tap")
	_drag(viewport, 4, far)
	_touch(viewport, 4, far, false)
	var got := hand.selected()
	got.sort()
	expected.sort()
	expect_eq(got, expected, "after leaving the radius no card of the segment is skipped")
	hand.clear_button.pressed.emit()
	# One fast flick from the press goes past the radius at once.
	_touch(viewport, 4, border["from"], true)
	_drag(viewport, 4, far)
	_touch(viewport, 4, far, false)
	var fast := hand.selected()
	fast.sort()
	expect_eq(fast, expected, "a fast move selects the same cards")
	await _close(scene)


func test_touch_tremor_guard_resets_on_cancel_second_finger_and_new_gesture() -> void:
	var scene := await _open()
	var hand := scene.hand as HandView
	var viewport := scene.get_parent() as Viewport
	var border := await _dense_border(scene)
	var slop := hand._swipe_slop()
	var a := border["a"] as CardFace
	var far: Vector2 = border["from"] + Vector2(slop * 4.0 + 60.0, 0)
	_touch(viewport, 1, border["from"], true)
	_touch(viewport, 2, far, true)
	_drag(viewport, 2, border["to"])
	_drag(viewport, 2, far)
	expect_eq(hand.selected(), [a.card], "a second finger neither starts nor moves the gesture")
	_touch(viewport, 2, far, false)
	_touch(viewport, 1, border["from"], false, true)
	_drag(viewport, 1, far)
	expect_eq(hand.selected(), [a.card], "a cancelled touch ends the gesture; later moves are ignored")
	hand.clear_button.pressed.emit()
	# Focus loss ends the gesture too.
	_touch(viewport, 1, border["from"], true)
	hand._notification(Node.NOTIFICATION_APPLICATION_FOCUS_OUT)
	_drag(viewport, 1, far)
	expect_eq(hand.selected(), [a.card], "focus loss ends the gesture")
	hand.clear_button.pressed.emit()
	# A new gesture starts with a fresh radius, from its own press point.
	_touch(viewport, 1, border["from"], true)
	_drag(viewport, 1, far)
	_touch(viewport, 1, far, false)
	expect(hand.selected().size() >= 3, "after a finished swipe the next gesture swipes again")
	hand.clear_button.pressed.emit()
	_touch(viewport, 1, border["from"], true)
	_drag(viewport, 1, border["to"])
	_touch(viewport, 1, border["to"], false)
	expect_eq(hand.selected(), [a.card], "the next gesture starts as a tap again")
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
