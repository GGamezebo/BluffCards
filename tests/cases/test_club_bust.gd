extends TestCase


func test_bust_fallback_lighting_and_cache() -> void:
	var bust := load("res://src/ui/components/portrait/club_bust.tscn").instantiate() as ClubBust
	var sensor := Tilt.new()
	bust.tilt = sensor
	tree.root.add_child(bust)
	bust.portrait_id = 67
	expect_eq(bust.face.texture.get_height(), 480, "local illustration")
	for id in range(2, 72):
		bust.portrait_id = id
		expect_eq(bust.face.texture.get_height(), 480, "portrait %d" % id)
	bust.portrait_id = 72
	expect(bust.face.texture is AtlasTexture, "unknown portrait uses atlas")
	sensor.leaned(Vector2.RIGHT, 1.0)
	await tree.process_frame
	await tree.process_frame
	var light: Vector2 = (bust.face.material as ShaderMaterial).get_shader_parameter("lean")
	expect(sensor.wanted and light.x > 0.9, "tilt moves light")
	bust.hide()
	expect(not sensor.wanted and not bust.is_processing(), "no sensor offscreen")
	var data := FileAccess.get_file_as_bytes(ClubBust.DIRECTORY + "35.webp")
	var old_root := ClubBust.web_root
	var previous := ClubBust._available
	ClubBust.web_root = "https://example.invalid/"
	ClubBust._available = PackedStringArray(["35"])
	bust.portrait_id = 35
	expect(bust.face.texture is AtlasTexture and bust._pending < 0, "no download while hidden")
	bust._pending = 35
	bust._received(HTTPRequest.RESULT_SUCCESS, 200, [], data)
	bust.show()
	bust.portrait_id = 35
	expect_eq(bust.face.texture.get_height(), 480, "decoded WebP reused")
	bust.portrait_id = 5
	bust._pending = 35
	bust._received(HTTPRequest.RESULT_SUCCESS, 200, [], data)
	expect(bust.face.texture is AtlasTexture, "late reply cannot replace another avatar")
	ClubBust._cache.erase(35)
	ClubBust.web_root = old_root
	ClubBust._available = previous
	bust.queue_free()
	await tree.process_frame
	expect(not sensor.wanted, "freed viewer releases tilt")
