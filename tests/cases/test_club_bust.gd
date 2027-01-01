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


## On the web the illustration comes later: the face of the atlas is never swapped in sight.
func test_a_downloaded_bust_never_jumps() -> void:
	var old_root := ClubBust.web_root
	var previous := ClubBust._available
	ClubBust.web_root = "http://127.0.0.1:1/"
	ClubBust._available = PackedStringArray(["35", "36", "37"])
	var bust := load("res://src/ui/components/portrait/club_bust.tscn").instantiate() as ClubBust
	bust.tilt = Tilt.new()
	tree.root.add_child(bust)
	# Only the replies given here count.
	bust.download.request_completed.disconnect(bust._received)
	bust.portrait_id = 35
	expect(bust._pending == 35 and bust.face.self_modulate.a == 0.0, "an empty place while it loads")
	bust._received(HTTPRequest.RESULT_SUCCESS, 200, [], FileAccess.get_file_as_bytes(ClubBust.DIRECTORY + "35.webp"))
	expect_eq(bust.face.texture.get_height(), 480, "the illustration")
	await tree.create_timer(bust.appear_sec + 0.1).timeout
	expect_eq(bust.face.self_modulate.a, 1.0, "faded in")
	bust.download.cancel_request()
	bust.portrait_id = 36
	bust._received(HTTPRequest.RESULT_CANT_CONNECT, 0, [], PackedByteArray())
	await tree.create_timer(bust.appear_sec + 0.1).timeout
	expect(bust.face.texture is AtlasTexture and bust.face.self_modulate.a == 1.0, "a failed download shows the atlas")
	bust.download.cancel_request()
	bust.patience_sec = 0.05
	bust.portrait_id = 37
	await tree.create_timer(bust.patience_sec + bust.appear_sec + 0.1).timeout
	expect(bust.face.texture is AtlasTexture and bust.face.self_modulate.a == 1.0, "so does a slow one")
	bust._received(HTTPRequest.RESULT_SUCCESS, 200, [], FileAccess.get_file_as_bytes(ClubBust.DIRECTORY + "36.webp"))
	expect(bust.face.texture is AtlasTexture, "the late illustration does not replace it in sight")
	bust.hide()
	bust.show()
	await tree.process_frame
	await tree.process_frame
	expect_eq(bust.face.texture.get_height(), 480, "the next showing has it")
	bust.portrait_id = 35
	expect(bust.face.texture.get_height() == 480 and bust.face.self_modulate.a == 1.0, "a known one is there at once")
	for id: int in [35, 36, 37]:
		ClubBust._cache.erase(id)
	ClubBust.web_root = old_root
	ClubBust._available = previous
	bust.queue_free()
	await tree.process_frame
