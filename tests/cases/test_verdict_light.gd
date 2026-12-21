extends TestCase

## The light of a check: neutral white behind the opened card until its face shows, then the verdict's
## colour (same for every observer); the penalty light of a taken pile (only `collect`, only its real
## receiver, inside the animation queue); no red mark of the turn on the seats.

const PenaltyLight = preload("res://src/game/scenes/table/penalty_light.gd")
const TRUTH_COLOR := Color("#ff3832")
const PILE_MINE := [44, 45, 46, 47, 9, 10, 20, 30, 31, 40, 50]


func _open() -> Node:
	var viewport := SubViewport.new()
	viewport.size = Vector2i(720, 1280)
	tree.root.add_child(viewport)
	var scene: Node = load("res://src/game/scenes/table/table.tscn").instantiate()
	viewport.add_child(scene)
	scene.initialize(scene._default_data())
	for i in 5:
		await tree.process_frame
	return scene


func _close(scene: Node) -> void:
	scene.deinit()
	scene.get_parent().queue_free()
	await tree.process_frame


func _wait_idle(scene: Node, limit_sec: float = 10.0) -> void:
	var waited := 0.0
	while scene.get("_busy") and waited < limit_sec:
		await tree.create_timer(0.05).timeout
		waited += 0.05


func _seat(scene: Node, seat: int) -> TableSeat:
	return (scene.get("_seat_nodes") as Dictionary).get(seat)


func _lights(scene: Node) -> Array[PenaltyLight]:
	var lights: Array[PenaltyLight] = [scene.own_penalty_light]
	for node in (scene.get("_seat_nodes") as Dictionary).values():
		lights.append((node as TableSeat).penalty_light)
	return lights


func _reveal_view(scene: Node, card: int, truth: bool, checker: int, loser: int) -> Dictionary:
	var view: Dictionary = scene.demo_view.data.duplicate(true)
	view["deal"]["phase"] = "reveal"
	view["deal"]["reveal"] = {"card": card, "truth": truth, "pick": 0, "checker": checker, "loser": loser, "count": 11, "rank": 11}
	return view


func _reveal_event(card: int, truth: bool, checker: int, loser: int) -> Dictionary:
	return {"t": "reveal", "seat": checker, "card": card, "pick": 0, "truth": truth, "loser": loser, "count": 11, "rank": 11}


## The table after the check, the pile taken: nothing on the cloth.
func _taken_view(scene: Node, loser: int) -> Dictionary:
	var view: Dictionary = scene.demo_view.data.duplicate(true)
	view["deal"]["phase"] = "open"
	view["deal"]["reveal"] = null
	view["deal"]["pile"] = 0
	view["deal"]["packet"] = 0
	view["deal"]["actor"] = 1
	view["seats"][loser]["cards"] = int(view["seats"][loser].get("cards", 5)) + 11
	return view


func _color_near(a: Color, b: Color, tolerance: float = 0.02) -> bool:
	return absf(a.r - b.r) <= tolerance and absf(a.g - b.g) <= tolerance and absf(a.b - b.b) <= tolerance


## The halo is white until the face shows, then turns to the server's verdict over ~0.3 s.
func _check_verdict(truth: bool, checker: int, loser: int) -> void:
	var scene := await _open()
	var trick := scene.trick as TrickView
	scene.match_events.ev_view.emit(_reveal_view(scene, 44, truth, checker, loser), [_reveal_event(44, truth, checker, loser)])
	await tree.create_timer(0.2).timeout
	expect(trick.flip_light.visible, "the halo is lit while the card lifts")
	expect(_color_near(trick.flip_light.tint(), Color.WHITE), "neutral white before the face shows")
	await trick.ev_face_showing
	expect(_color_near(trick.flip_light.tint(), Color.WHITE), "the verdict starts from white")
	await tree.create_timer(trick.verdict_sec * 0.5).timeout
	var receiver: PenaltyLight = scene.own_penalty_light if loser == 0 else _seat(scene, loser).penalty_light
	expect(receiver.visible and receiver.self_modulate.a > 0.0, "receiver lights during the flip")
	var halfway := trick.flip_light.tint()
	expect(halfway.g < 0.995 or truth == false, "the colour is on its way (truth)")
	await tree.create_timer(trick.verdict_sec).timeout
	var power: float = trick.check_light.CARD_POWER
	if truth:
		expect(_color_near(trick.flip_light.tint(), TRUTH_COLOR), "a mistaken check turns the halo red")
		expect(trick.flip_light.self_modulate.a > power and trick.flip_light.self_modulate.a < power * trick.success_boost, "the loss light lifts above idle and stays below a catch")
	else:
		expect(_color_near(trick.flip_light.tint(), Color.WHITE), "the bluff is caught: white")
		expect(trick.flip_light.self_modulate.a > power * 1.05, "the caught bluff's white is a little brighter")
	await _wait_idle(scene)
	expect(trick.flip_light.visible, "the light stays until the card leaves")
	expect_eq(trick._opened, 0, "the checked slot stays open after the server view lands")
	expect(trick.backs.get_child_count() == 3, "the neighbours stay on the cloth")
	expect(receiver.visible and receiver.self_modulate.r > receiver.self_modulate.g, "receiver stays red until collection")
	# The card leaves: back to neutral, the halo off.
	var sources := trick.loose_sources()
	sources[0]["depart"].call()
	expect(not trick.flip_light.visible and _color_near(trick.flip_light.tint(), Color.WHITE), "the light leaves with the card")
	await _close(scene)


func test_verdict_light_truth_for_the_checker() -> void:
	await _check_verdict(true, 0, 0)


func test_verdict_light_bluff_for_the_checker() -> void:
	await _check_verdict(false, 0, 3)


func test_verdict_light_is_the_same_for_an_observer() -> void:
	# Seat 2 checks seat 3: the local player (seat 0) only watches and sees the same light.
	await _check_verdict(true, 2, 2)
	await _check_verdict(false, 2, 3)


## Plays the events and records which penalty lights burned and for how long.
func _play_watching(scene: Node, view: Dictionary, events: Array) -> Dictionary:
	var started := {}
	var ended := {}
	var peak := {}
	var first_color := {}
	var last_color := {}
	scene.match_events.ev_view.emit(view, events)
	var begun := Time.get_ticks_msec()
	while Time.get_ticks_msec() - begun < 12000:
		await tree.process_frame
		var now := Time.get_ticks_msec()
		for light in _lights(scene):
			var key := str(light.get_path())
			if light.visible and light.self_modulate.a > 0.0:
				if not started.has(key):
					started[key] = now
					first_color[key] = light.self_modulate
				ended[key] = now
				peak[key] = maxf(float(peak.get(key, 0.0)), light.self_modulate.a)
				last_color[key] = light.self_modulate
		if not scene.get("_busy") and now - begun > 300:
			break
	return {"started": started, "ended": ended, "peak": peak, "first": first_color, "last": last_color}


func test_pile_taken_by_an_opponent_lights_that_portrait() -> void:
	var scene := await _open()
	var masha := _seat(scene, 3)
	var report := await _play_watching(scene, _taken_view(scene, 3), [{"t": "collect", "seat": 3, "count": 11}])
	var key := str(masha.penalty_light.get_path())
	expect_eq((report["started"] as Dictionary).size(), 1, "exactly one light burns: the receiver's")
	expect((report["started"] as Dictionary).has(key), "it is the portrait of the player who took the pile")
	var span := float((report["ended"] as Dictionary).get(key, 0)) - float((report["started"] as Dictionary).get(key, 0))
	expect(span >= 600.0 and span <= 3000.0, "the light covers the flight and fade (%d ms)" % span)
	expect(_color_near(report["first"][key], Color.WHITE, 0.1), "it starts white")
	var last: Color = report["last"][key]
	expect(last.r > last.b + 0.15, "it ends a muted red")
	expect(last.r < 0.85, "the red is muted, not alarm red")
	expect(not masha.penalty_light.visible, "the light is out when the replay ends")
	expect(not scene.own_penalty_light.visible, "the own counter stays dark")
	await _close(scene)


func test_pile_taken_by_me_lights_my_counter() -> void:
	var scene := await _open()
	var view := _taken_view(scene, 0)
	view["hand"] = PILE_MINE
	view["seats"][0]["cards"] = PILE_MINE.size()
	var report := await _play_watching(scene, view, [{"t": "collect", "seat": 0, "count": 11, "cards": PILE_MINE}])
	expect_eq((report["started"] as Dictionary).size(), 1, "exactly one light burns")
	expect((report["started"] as Dictionary).has(str(scene.own_penalty_light.get_path())), "the own card counter lights up")
	expect(not scene.own_penalty_light.visible, "and goes out")
	await _close(scene)


func test_draw_and_deal_have_no_penalty_light() -> void:
	var scene := await _open()
	var view: Dictionary = scene.demo_view.data.duplicate(true)
	var report := await _play_watching(scene, view, [{"t": "draw", "seat": 1, "count": 2}, {"t": "draw", "seat": 3, "count": 1}])
	expect((report["started"] as Dictionary).is_empty(), "a plain draw never lights a portrait")
	var dealt := await _play_watching(scene, view.duplicate(true), [{"t": "deal", "seat": -1, "count": 2}, {"t": "draw", "seat": 2, "count": 2}])
	expect((dealt["started"] as Dictionary).is_empty(), "the deal never lights a portrait")
	await _close(scene)


## A four right after the take: its spotlight starts only when the penalty light is out.
func test_four_after_a_take_does_not_overlap_the_light() -> void:
	var scene := await _open()
	var view := _taken_view(scene, 3)
	view["seats"][3]["minus"] = [11]
	view["deal"]["dead"] = [{"rank": 0, "seat": 0}, {"rank": 1, "seat": 1}, {"rank": 11, "seat": 3}]
	scene.match_events.ev_view.emit(view, [{"t": "collect", "seat": 3, "count": 11}, {"t": "four", "seat": 3, "rank": 11, "count": 4}])
	var overlap := 0
	var lit := 0
	var begun := Time.get_ticks_msec()
	while Time.get_ticks_msec() - begun < 15000:
		await tree.process_frame
		var burning := _lights(scene).any(func(light: PenaltyLight) -> bool: return light.visible)
		lit += 1 if burning else 0
		if burning and scene.four_burst.visible:
			overlap += 1
		if not scene.get("_busy") and Time.get_ticks_msec() - begun > 300:
			break
	expect(lit > 0, "the take lit its receiver first")
	expect_eq(overlap, 0, "the four's spotlight never shares the screen with the penalty light")
	await _close(scene)


## A turn change while the light burns puts it out at once, and the queue does not wait for it.
func test_turn_change_puts_the_light_out() -> void:
	var scene := await _open()
	var masha := _seat(scene, 3)
	scene.match_events.ev_view.emit(_taken_view(scene, 3), [{"t": "collect", "seat": 3, "count": 11}])
	var waited := 0.0
	while not masha.penalty_light.visible and waited < 6.0:
		await tree.create_timer(0.02).timeout
		waited += 0.02
	expect(masha.penalty_light.visible, "the light burns after the take")
	var next := _taken_view(scene, 3)
	next["deal"]["actor"] = 2
	scene._apply(next, [])
	expect(not masha.penalty_light.visible and not masha.penalty_light.is_shining(), "the new turn puts the light out")
	await _wait_idle(scene)
	expect(not scene.get("_busy"), "the queue is not left waiting on a dead light")
	await _close(scene)


func test_seats_wear_no_red_turn_mark() -> void:
	var scene := await _open()
	for seat_node in (scene.get("_seat_nodes") as Dictionary).values():
		var seat := seat_node as TableSeat
		expect(not "highlight" in seat, "the red claim rim is gone")
		for panel in seat.find_children("*", "Panel", true, false):
			var variation := (panel as Control).theme_type_variation
			expect(variation != &"NoirArchTarget" and variation != &"NoirRoundTarget", "no red target style on a seat")
	var acting := _seat(scene, 1)
	acting.setup({"seat": 1, "cards": 4}, "Ира", true, false, 0.5)
	expect(acting.turn_glow.core.default_color.is_equal_approx(Color(0.973, 0.91, 0.69)), "the timer uses the light gold highlight")
	expect(acting.turn_glow.core.width >= 5.0, "the portrait timer spans at least two pixels at 320px width")
	expect(absf(acting.turn_glow.ratio - 0.5) < 0.01, "the timer still melts with the time left")
	await _close(scene)
