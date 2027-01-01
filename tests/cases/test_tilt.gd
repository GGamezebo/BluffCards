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
	tilt.watch(self, true)
	await tree.process_frame
	await tree.process_frame
	expect(source.begun == 1 and source.frames > 0, "a view needs it")
	tilt.lean = Vector2.ONE
	tilt.watch(self, false)
	await tree.process_frame
	await tree.process_frame
	expect_eq([source.ended, tilt.lean], [1, Vector2.ZERO], "the sensor is off again")
	tilt.watch(self, true)
	await tree.process_frame
	await tree.process_frame
	source.stop()
	var frames := source.frames
	await tree.process_frame
	expect_eq([source.ended, source.frames], [2, frames], "a stopped source is silent")


func test_every_view_on_screen_keeps_the_sensor_on() -> void:
	var tilt := _tilt()
	var other := RefCounted.new()
	tilt.watch(self, true)
	tilt.watch(self, true)
	tilt.watch(other, true)
	tilt.watch(self, false)
	expect(tilt.wanted, "one view is gone, the other one still needs the lean")
	tilt.watch(other, false)
	expect(not tilt.wanted, "nobody is left")


## The pictures of the main menu, the header with Masha and the buttons: the farther a layer, the longer its path; the bright character
## goes the other way; no edge of a layer shows inside the picture.
func test_menu_pictures_lean_in_layers() -> void:
	var lobby: Node = load("res://src/game/scenes/lobby/lobby.tscn").instantiate()
	var home := lobby.get_node("Column/Frame/Windows/Home/Scroll/Box")
	var pictures: Array[TiltLayers] = [home.get_node("Quick/Row/Quick4/Hit/Shape/Art"), home.get_node("Quick/Row/Quick6/Hit/Shape/Art"),
		home.get_node("Tournaments/Door/Shape/Art"), home.get_node("Hero/Art")]
	var tilt := _tilt()
	for picture in pictures:
		expect_eq(picture.layers.size(), picture.depths.size(), "a depth for every layer")
		picture.owner = null
		picture.get_parent().remove_child(picture)
		picture.tilt = tilt
		picture.set_anchors_preset(Control.PRESET_TOP_LEFT)
		picture.size = Vector2(326, 240)
		tree.root.add_child(picture)
	lobby.free()
	expect(tilt.wanted, "on screen they need the lean")
	for lean: Vector2 in [Vector2(1, 0), Vector2(-1, 0), Vector2(0, 1), Vector2(0, -1)]:
		tilt.lean = lean
		await tree.process_frame
		await tree.process_frame
		for picture in pictures:
			var paths: Array[float] = []
			for layer in picture.layers:
				paths.append(layer.offset_transform_position.dot(-lean))
			var sorted := paths.duplicate()
			sorted.sort()
			sorted.reverse()
			expect_eq(paths, sorted, "from the farthest layer to the nearest")
			expect(paths[0] > 0.0 and paths[-1] < 0.0, "the backdrop and the character part")
			var far := picture.layers[0]
			var seen := Rect2(far.position + far.offset_transform_position, far.size)
			var star := picture.layers[-1]
			var front := Rect2(star.position + star.offset_transform_position, star.size)
			expect(seen.position.y <= 0.0 and seen.end.x >= 326.0 and seen.end.y >= 240.0, "no bare edge of the backdrop at %s" % lean)
			expect(front.position.x <= 0.0 and front.end.y >= 240.0, "no bare edge of the character at %s" % lean)
	pictures[0].hide()
	expect(tilt.wanted, "one is hidden, the others still lean")
	for picture in pictures:
		picture.queue_free()
	await tree.process_frame
	await tree.process_frame
	expect(not tilt.wanted, "left, nobody needs the sensor")


## A newcomer's header: Masha stands aside alone before the city, and her layer never cuts her picture off.
func test_masha_stands_alone_for_a_newcomer() -> void:
	var lobby: Node = load("res://src/game/scenes/lobby/lobby.tscn").instantiate()
	var home: HomeWindow = lobby.get_node("Column/Frame/Windows/Home")
	var art: TiltLayers = home.hero.get_node("Art")
	var picture := home.masha.texture.get_size()
	home.set_first_visit(true)
	expect(not home.men.visible, "the men are not behind the block")
	for window: Vector2 in [Vector2(720, 495), Vector2(712, 372), Vector2(783, 1088)]:
		var width := (home.masha.anchor_right - home.masha.anchor_left) * window.x
		expect(width >= window.y * picture.x / picture.y, "room for the whole of her at %s" % window)
	expect_eq([art.layers.front().anchor_left, art.layers.front().anchor_right], [0.0, 1.0], "the city fills the header")
	home.set_first_visit(false)
	expect(home.men.visible, "a player sees all three")
	expect_eq([home.masha.anchor_left, home.masha.anchor_right], [0.0, 1.0], "she is in the middle again")
	lobby.free()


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


## The offer of the welcome: its two buttons shine and light the smoke where they really stand.
func test_welcome_buttons_glow_with_the_lean() -> void:
	var viewport := SubViewport.new()
	viewport.size = Vector2i(720, 1558)
	tree.root.add_child(viewport)
	var lobby: Node = load("res://src/game/scenes/lobby/lobby.tscn").instantiate()
	lobby.profile = PlayerProfile.new()
	viewport.add_child(lobby)
	lobby.initialize(lobby._default_data())
	lobby.profile.apply({"user_id": "glow", "named": false})
	var backdrop: WelcomeBackdrop = lobby._backdrop
	backdrop.glow_sec = 0.1
	expect_eq(backdrop.button_light(), 0.0, "no glow before the offer")
	lobby._challenge.backs[0].pressed.emit()
	await tree.create_timer(lobby._challenge.flip_sec + 0.4).timeout
	expect_eq(backdrop.button_light(), 1.0, "the buttons shine with the offer")
	var lamp := backdrop.smoke.material as ShaderMaterial
	var play: Button = lobby._offer.get_node("Play")
	var skip: Button = lobby.get_node("Welcome/Box/SkipSlot/Skip")
	for pair: Array in [[play, "play"], [skip, "skip"]]:
		var rect: Rect2 = pair[0].get_global_rect()
		expect_eq([lamp.get_shader_parameter(pair[1] + "_at"), lamp.get_shader_parameter(pair[1] + "_half")], [rect.get_center(), rect.size * 0.5], "the light stands at %s" % pair[1])
		expect_eq(pair[0].get_child(0), pair[0].get_node("Rim"), "the outline lies under the tail")
	var rim: ButtonRim = play.get_node("Rim")
	backdrop.tilt.lean = Vector2(1, 0)
	backdrop._process(0.0)
	rim._process(0.0)
	expect_eq(lamp.get_shader_parameter("button_shift"), Vector2(backdrop.glow_shift.x, 0), "the glow slides with the lean")
	expect_eq((rim.material as ShaderMaterial).get_shader_parameter("lean"), Vector2(1, 0), "so does the glint")
	expect(rim.material != skip.get_node("Rim").material, "each outline has its own light")
	backdrop.tilt.lean = Vector2.ZERO
	lobby._welcome.hide()
	expect(not rim.is_processing(), "hidden, it rests")
	lobby.deinit()
	viewport.queue_free()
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
