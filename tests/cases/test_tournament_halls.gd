extends TestCase

## Halls of the paid tournaments: each fee has its own cloth and the same hue in the air behind the
## players; the free tournament and every other game keep the room's teal, also right after a hall;
## an equipped cloth wins; the rail is never tinted.

const FEES: Array[int] = [100, 500, 2500, 10000, 50000]


func test_every_hall_has_its_own_light() -> void:
	var scene := await _open()
	var room := scene.club_room as ClubRoom
	var seen: Array[Color] = []
	for i in FEES.size():
		var fee := FEES[i]
		await _show(scene, "public", "series", fee)
		var tint := room.felt.modulate
		expect(tint != Color.WHITE and not seen.has(tint), "fee %d has a cloth of its own" % fee)
		seen.append(tint)
		for layer: Control in [room.night, room.backdrop_glow]:
			expect_eq(layer.modulate, room.halls.airs[i], "fee %d: the air has the hall's hue" % fee)
		for part: CanvasItem in [room, room.rail, room.rail_shadow, room.rail_glint]:
			expect_eq(part.modulate, Color.WHITE, "fee %d: %s keeps its colours" % [fee, part.name])
	await _close(scene)


func test_other_games_get_the_teal_back() -> void:
	var scene := await _open()
	var room := scene.club_room as ClubRoom
	var teal := room.felt.color
	for game: Array in [["public", "series", 0], ["public", "quick", 0], ["friends", "series", 2500]]:
		await _show(scene, "public", "series", 2500, 2)
		expect(room.modulate != Color.WHITE, "the final is warmer")
		await _show(scene, game[0], game[1], game[2])
		_expect_plain(room, teal, str(game))
	await _close(scene)


func test_equipped_cloth_wins() -> void:
	var scene := await _open()
	var room := scene.club_room as ClubRoom
	var teal := room.felt.color
	scene.profile = scene.profile.duplicate(true)
	scene.profile.season_pass = {"equipped": {"cloth": "cloth:blue"}}
	await _show(scene, "public", "series", 2500)
	_expect_plain(room, scene.CLOTHS["cloth:blue"], "own cloth")
	scene.profile.season_pass = {}
	await _show(scene, "public", "quick", 0)
	_expect_plain(room, teal, "cloth taken off")
	await _close(scene)


func _expect_plain(room: ClubRoom, cloth: Color, what: String) -> void:
	expect_eq(room.felt.color, cloth, what + ": the cloth")
	for part: CanvasItem in [room, room.felt, room.night, room.backdrop_glow]:
		expect_eq(part.modulate, Color.WHITE, "%s: no tint on %s" % [what, part.name])


func _open() -> Node:
	var scene: Node = load("res://src/game/scenes/table/table.tscn").instantiate()
	tree.root.add_child(scene)
	scene.initialize(scene._default_data())
	await tree.process_frame
	return scene


func _show(scene: Node, kind: String, mode: String, fee: int, deal_no := 1) -> void:
	var view: Dictionary = scene.demo_view.data.duplicate(true)
	view.merge({"kind": kind, "mode": mode, "fee": fee, "deal_no": deal_no}, true)
	scene.match_events.ev_view.emit(view, [])
	for i in 2:
		await tree.process_frame


func _close(scene: Node) -> void:
	scene.deinit()
	scene.queue_free()
	await tree.process_frame
