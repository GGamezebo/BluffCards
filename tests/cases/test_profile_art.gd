extends TestCase

## A profile never changes the identity of the player when switching portrait sources.
func test_profile_art_uses_own_portrait_and_watches_only_on_screen() -> void:
	var art := load("res://src/game/scenes/lobby/profile_art.tscn").instantiate() as ProfileArt
	var sensor := Tilt.new()
	art.tilt = sensor
	art.size = Vector2(852, 690)
	art.hide()
	tree.root.add_child(art)
	expect(not sensor.wanted and not art.is_processing(), "hidden profile stays idle")
	art.setup(1)
	expect(art.large.visible and art.large.texture.get_height() > 1000 and not art.portrait.visible, "large illustration")
	art.show()
	var bounds := art.large.get_rect()
	sensor.leaned(Vector2.RIGHT, 1.0)
	await tree.process_frame
	await tree.process_frame
	var shift: Vector2 = (art.city.material as ShaderMaterial).get_shader_parameter("lean")
	expect(sensor.wanted and shift.x > 0.9, "city receives tilt")
	expect_eq(art.large.get_rect(), bounds, "portrait stays fixed")
	art.setup(0)
	expect(art.large.visible and art.large.texture == art.illustrations[0], "different large portrait")
	for id in art.portrait.count:
		art.setup(id)
		if not art.illustrations.has(id):
			expect(not art.large.visible and art.portrait.visible and art.portrait.portrait_id == id, "atlas face %d" % id)
	art.hide()
	expect(not sensor.wanted and not art.is_processing(), "closing releases the sensor")
	art.show()
	art.queue_free()
	await tree.process_frame
	expect(not sensor.wanted, "leaving the tree releases the sensor")
