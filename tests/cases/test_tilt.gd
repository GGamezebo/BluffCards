extends TestCase

## The lean of the device: the feel of `Tilt`, the maths of the browser sensor, and the welcome's layers
## that follow it.

const FRAME := 1.0 / 60.0


func _tilt() -> Tilt:
	return Tilt.new()


func test_turn_leans_and_comes_back() -> void:
	var tilt := _tilt()
	var turn := Vector3(0.0, deg_to_rad(tilt.full_angle_deg), 0.0)
	for i in 12:
		tilt.turned(turn / 12.0, FRAME)
	for i in 20:
		tilt.turned(Vector3.ZERO, FRAME)
	expect(tilt.lean.x > 0.7 and absf(tilt.lean.y) < 0.001, "turned around y: leaned sideways (%s)" % tilt.lean)
	for i in 60 * 20:
		tilt.turned(Vector3.ZERO, FRAME)
	expect(tilt.lean.length() < 0.02, "held still, the new pose becomes the middle")
	for i in 300:
		tilt.turned(Vector3(0.2, 0.2, 0.0), FRAME)
	expect(tilt.lean.length() <= 1.0, "never more than full")
	for i in 60:
		tilt.turned(Vector3(0.0, 0.0, 0.3), FRAME)
	tilt.reset()
	expect_eq(tilt.lean, Vector2.ZERO, "reset")


func test_shake_does_not_jerk_the_picture() -> void:
	var tilt := _tilt()
	var most := 0.0
	var before := Vector2.ZERO
	for i in 60:
		tilt.turned(Vector3(0.0, 0.03 if i % 2 == 0 else -0.03, 0.0), FRAME)
		most = maxf(most, (tilt.lean - before).length())
		before = tilt.lean
	expect(most < 0.02, "a tremble of the hand is smoothed (%.3f per frame)" % most)


func test_browser_angles_become_turns() -> void:
	var held := Vector3(20.0, 50.0, 0.0)
	var side := WebTilt.turn_between(held, held + Vector3(0.0, 0.0, 6.0))
	expect(side.is_equal_approx(Vector3(0.0, deg_to_rad(6.0), 0.0)), "gamma = around y (%s)" % side)
	var top := WebTilt.turn_between(held, held + Vector3(0.0, 6.0, 0.0))
	expect(top.is_equal_approx(Vector3(deg_to_rad(6.0), 0.0, 0.0)), "beta = around x (%s)" % top)
	expect_eq(WebTilt.turn_between(held, held), Vector3.ZERO, "a still phone")
	var over := WebTilt.turn_between(Vector3(359.0, 0.0, 0.0), Vector3(1.0, 0.0, 0.0))
	expect(over.is_equal_approx(Vector3(0.0, 0.0, deg_to_rad(2.0))), "alpha passes 360 without a jump (%s)" % over)
	# An upright phone: the browser swaps the angles, the pose is nearly the same.
	var upright := WebTilt.turn_between(Vector3(0.0, 89.5, 0.0), Vector3(180.0, 90.5 - 1.0, 179.9))
	expect(upright.length() < deg_to_rad(2.0), "upright phone: no jump (%s)" % upright)


func test_landscape_turns_follow_the_screen() -> void:
	var turn := Vector3(0.0, 0.1, 0.0)
	expect_eq(WebTilt.on_screen(turn, 0.0), turn, "portrait")
	expect(WebTilt.on_screen(turn, 90.0).is_equal_approx(Vector3(-0.1, 0.0, 0.0)), "the device's y points left")
	expect(WebTilt.on_screen(turn, 270.0).is_equal_approx(Vector3(0.1, 0.0, 0.0)), "the device's y points right")


func test_source_reads_only_while_wanted() -> void:
	var tilt := _tilt()
	var source := _Counter.new()
	source.start(tree, tilt)
	await tree.process_frame
	await tree.process_frame
	expect_eq([source.begun, source.frames], [0, 0], "nobody needs the lean: no sensor")
	tilt.wanted = true
	await tree.process_frame
	await tree.process_frame
	expect(source.begun == 1 and source.frames > 0, "a view needs it")
	tilt.lean = Vector2.ONE
	tilt.wanted = false
	await tree.process_frame
	await tree.process_frame
	expect_eq([source.ended, tilt.lean], [1, Vector2.ZERO], "the sensor is off again")
	tilt.wanted = true
	await tree.process_frame
	await tree.process_frame
	source.stop()
	var frames := source.frames
	await tree.process_frame
	expect_eq([source.ended, source.frames], [2, frames], "a stopped source is silent")


func test_welcome_layers_follow_the_lean() -> void:
	var viewport := SubViewport.new()
	viewport.size = Vector2i(720, 1560)
	tree.root.add_child(viewport)
	var backdrop: WelcomeBackdrop = load("res://src/game/scenes/lobby/welcome_backdrop/welcome_backdrop.tscn").instantiate()
	backdrop.tilt = _tilt()
	viewport.add_child(backdrop)
	expect(backdrop.tilt.wanted, "on screen it needs the lean")
	backdrop.place(Rect2(0, 480, 720, 398), Rect2(400, 700, 250, 124))
	await tree.process_frame
	expect_eq(backdrop.smoke.size, Vector2(720, 1560), "the smoke covers the whole screen")
	expect_eq(backdrop.band.get_global_rect(), Rect2(0, 480, 720, 398), "the art stands in its slot")
	for lean: Vector2 in [Vector2(1, 0), Vector2(-1, 0), Vector2(0, 1), Vector2(0, -1)]:
		backdrop.tilt.lean = lean
		await tree.process_frame
		await tree.process_frame
		var art := backdrop.art.offset_transform_position
		var smoke: Vector2 = (backdrop.plume_rect.material as ShaderMaterial).get_shader_parameter("shift")
		expect(art.is_equal_approx(-lean * backdrop.art_shift), "the art goes against the lean")
		expect(smoke.length() > 0.0 and smoke.length() < art.length(), "the smoke follows less")
		var picture := Rect2(backdrop.art.position + art, backdrop.art.size)
		expect(picture.position.x <= 0.0 and picture.position.y <= 0.0 and picture.end.y >= 398.0, "no bare edge at %s" % lean)
	backdrop.hide()
	expect(not backdrop.tilt.wanted, "hidden, it needs nothing")
	backdrop.show()
	var tilt := backdrop.tilt
	expect(tilt.wanted, "shown again")
	viewport.queue_free()
	await tree.process_frame
	await tree.process_frame
	expect(not tilt.wanted, "left, it needs nothing")


func test_welcome_light_and_smoke() -> void:
	var backdrop: WelcomeBackdrop = load("res://src/game/scenes/lobby/welcome_backdrop/welcome_backdrop.tscn").instantiate()
	backdrop.spread_sec = 0.3
	backdrop.light_delay = 0.0
	backdrop.light_sec = 0.2
	backdrop.light_out_sec = 0.1
	backdrop.calm_sec = 0.1
	tree.root.add_child(backdrop)
	backdrop.play()
	expect_eq(backdrop.light(), 0.0, "dark at first")
	await tree.create_timer(0.4).timeout
	expect_eq(backdrop.light(), 1.0, "the brightest light at the cards")
	expect_eq((backdrop.plume_rect.material as ShaderMaterial).get_shader_parameter("spread"), 1.0, "smoke everywhere")
	backdrop.calm()
	await tree.create_timer(0.25).timeout
	expect_eq(backdrop.light(), 0.0, "an opened card puts it out")
	var quiet := float((backdrop.smoke.material as ShaderMaterial).get_shader_parameter("strength"))
	expect(quiet > 0.0 and quiet < 0.6, "the smoke stays, thinner")
	backdrop.queue_free()
	await tree.process_frame


class _Counter extends TiltSource:
	var begun: int = 0
	var ended: int = 0
	var frames: int = 0

	func _begin() -> void:
		begun += 1

	func _end() -> void:
		ended += 1

	func _read(_delta: float) -> void:
		frames += 1
