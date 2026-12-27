extends TestCase

## «Бонусы мастерства» on the client: signs under every row of the result and of a finished game, the own
## split of chips, the table's flash once per bonus. Rules and money are the server's (server/ts/test).

const SET := "res://src/common/awards/award_set.tres"


func _open(path: String, data: Dictionary, record: Dictionary = {}) -> Node:
	var viewport := SubViewport.new()
	viewport.size = Vector2i(720, 1280)
	tree.root.add_child(viewport)
	var scene: Node = load(path).instantiate()
	scene.match_events = MatchEvents.new()
	if not data.is_empty():
		scene.demo_view = TableView.new()
		scene.demo_view.data = data
	if path.ends_with("result.tscn"):
		scene.table_view = TableView.new()
	viewport.add_child(scene)
	scene.initialize({"record": record} if not record.is_empty() else scene._default_data())
	for i in 5:
		await tree.process_frame
	return scene


func _close(scene: Node) -> void:
	scene.deinit()
	scene.get_parent().queue_free()
	await tree.process_frame


func _demo(path: String) -> Dictionary:
	var scene: Node = load(path).instantiate()
	var data: Dictionary = scene.demo_view.data.duplicate(true)
	scene.free()
	return data


func _items(raw: Array) -> Array:
	return raw.map(func(a: Array) -> Dictionary: return {"id": a[0], "count": a[1], "coins": a[2]})


func _strip(scene: Node, seat: int) -> AwardStrip:
	if seat == scene.table_view.own_seat():
		return scene.personal_awards
	for row in scene.places_box.get_children():
		if int(row.get_meta("seat", -1)) == seat:
			return row.awards
	return null


const RESULT := "res://src/game/scenes/result/result.tscn"
const TABLE := "res://src/game/scenes/table/table.tscn"


func test_everybodys_awards_and_the_own_split() -> void:
	var data := _demo(RESULT)
	data["result"].merge({"prizes": {"0": 23, "1": 31}, "coins": 23, "final": true,
		"awards": {"0": _items([["lens", 3, 3], ["mask", 1, 2], ["fan", 1, 3]]), "1": _items([["lens", 1, 1]])}}, true)
	var scene := await _open(RESULT, data)
	var own := _strip(scene, 0)
	expect(own.visible and own.split.visible, "own signs with the split")
	expect_eq([own.place_value.text, own.bonus_value.text], ["+15", "+8"], "place and bonuses add up to the row's chips")
	expect_eq(own.badges.get_child_count(), 3, "a sign per kind")
	var other := _strip(scene, 1)
	expect(not other.visible, "the others' signs wait in the closed row")
	await _toggle(scene, 1)
	expect(other.visible and not other.split.visible, "others show signs only")
	expect(not _strip(scene, 2).visible, "no empty strip")
	(own.badges.get_child(0) as Button).pressed.emit()
	expect(own.hint.visible and own.hint.text.contains("×3") and own.hint.text.contains("+3"), "a tap explains: count and sum")
	expect(scene.moment_block.visible, "the moment stays")
	await _close(scene)


func _row(scene: Node, seat: int) -> ResultRow:
	for row: ResultRow in scene.places_box.get_children():
		if int(row.get_meta("seat", -1)) == seat:
			return row
	return null


func _toggle(scene: Node, seat: int) -> void:
	_row(scene, seat).toggle.pressed.emit()
	await tree.create_timer(0.45).timeout


func test_rows_are_one_line_and_open_by_a_tap() -> void:
	var data := _demo(RESULT)
	data["result"].merge({"prizes": {"0": 23, "1": 31}, "coins": 23, "final": true,
		"awards": {"0": _items([["lens", 3, 3]]), "1": _items([["lens", 1, 1], ["shield", 1, 5]])}}, true)
	var scene := await _open(RESULT, data)
	await tree.create_timer(0.5).timeout
	var heights: Array = scene.places_box.get_children().map(func(r: Control) -> float: return r.size.y)
	expect_eq(heights.min(), heights.max(), "every row is one line high")
	var row := _row(scene, 1)
	expect(row.mark.visible and not _row(scene, 2).mark.visible, "only a row with bonuses is marked")
	expect(_row(scene, 2).toggle.disabled, "a plain row does not open")
	var line := row.size.y
	await finger(row, 0.0)
	await tree.create_timer(0.12).timeout
	expect(row.size.y > line and row.size.y < line + row.awards.size.y, "it grows smoothly")
	await tree.create_timer(0.4).timeout
	expect_eq(row.size.y, line + row.awards.size.y, "open to the whole height of the signs")
	scene.table_view.set_view(scene.table_view.data)
	scene._render()
	await tree.process_frame
	await tree.process_frame
	row = _row(scene, 1)
	expect(row.is_open and row.awards.visible, "a repeated view keeps it open")
	await _toggle(scene, 1)
	expect(not row.awards.visible and row.size.y == line, "the second tap takes the signs back")
	await _close(scene)


func test_awards_wait_for_the_final_result() -> void:
	var data := _demo(RESULT)
	data["result"].merge({"final": false, "awards": {"1": _items([["lens", 1, 1]])}}, true)
	var scene := await _open(RESULT, data)
	expect(not _strip(scene, 1).visible, "nothing of others before the end")
	await _close(scene)


func test_record_keeps_awards_and_old_records_stay_plain() -> void:
	var players: Array = []
	for i in 4:
		players.append({"name": "Лиса", "avatar": 7, "seat": i, "place": i + 1, "minus": i, "coins": 10, "me": i == 0})
	var record := {"id": "g", "match": "m", "kind": "public", "mode": "quick", "size": 4, "fee": 0, "started": 1798296964781,
		"ended": 1798296964781, "place": 1, "coins": 10, "state": "done", "seen": true, "players": players}
	expect(not GameRecord.new(record).to_view()["result"].has("awards"), "an old record invents nothing")
	var scene := await _open(RESULT, {}, record)
	for i in 4:
		expect(not _strip(scene, i).visible, "old record: no strip")
	await _close(scene)
	players[2]["awards"] = _items([["shield", 1, 5], ["later_kind", 1, 1]])
	scene = await _open(RESULT, {}, record)
	var strip := _strip(scene, 2)
	await _toggle(scene, 2)
	expect(strip.visible, "another player's awards in the archive")
	expect_eq(strip.badges.get_child_count(), 2, "an unknown kind still shows its chips")
	expect(scene._glint == null, "the archive does not replay the glint")
	await _close(scene)


func test_broken_awards_are_skipped() -> void:
	expect_eq(AwardSet.paid(null).size(), 0, "no list")
	expect_eq(AwardSet.paid([1, "x", {"id": "lens"}, {"id": "lens", "coins": 1}]).size(), 1, "only paid ones")


func test_rarest_by_share_then_place() -> void:
	var looks := load(SET) as AwardSet
	var awards := {"0": _items([["lens", 1, 1]]), "1": _items([["mask", 1, 2]]), "2": _items([["mask", 1, 2], ["fan", 1, 3]])}
	expect_eq(looks.rarest(awards, [[2], [0], [1]]), [2, "mask"], "the rarest kind, the better place")
	expect_eq(looks.rarest({}, [[0], [1]]), [], "nobody earned any")


func test_table_flash_once_and_never_blocks() -> void:
	var data := _demo(TABLE)
	data["game"] = "g1"
	var scene := await _open(TABLE, data)
	var shown := [0]
	scene.award_fx.ev_shown.connect(func() -> void: shown[0] += 1)
	var next := data.duplicate(true)
	next["bonus"] = 5
	var event := {"t": "award", "seat": 0, "no": 1, "awards": _items([["fan", 1, 3], ["mask", 1, 2]])}
	scene.match_events.ev_view.emit(next, [event])
	await tree.process_frame
	await tree.process_frame
	expect_eq(shown[0], 1, "one flash for several bonuses")
	expect_eq(scene.award_fx.amount.text, "+5", "their sum")
	expect(not scene._busy, "the table does not wait for it")
	expect(not scene.own_bonus_badge.visible, "the sum waits for its chips")
	expect_eq(scene.award_fx.mouse_filter, Control.MOUSE_FILTER_IGNORE, "takes no input")
	await tree.create_timer(1.4).timeout
	expect(not scene.award_fx.is_playing(), "about a second")
	expect(scene.own_bonus_badge.visible and scene.own_bonus_label.text == "+5", "the sum on the own plate")
	scene.match_events.ev_view.emit(next, [event])
	await tree.process_frame
	await tree.process_frame
	expect_eq(shown[0], 1, "the same bonus is not shown twice")
	await _close(scene)


func test_reconnect_shows_the_sum_without_the_flash() -> void:
	var data := _demo(TABLE)
	data["bonus"] = 4
	var scene := await _open(TABLE, data)
	expect(scene.own_bonus_badge.visible and scene.own_bonus_label.text == "+4", "the sum is back")
	expect(not scene.award_fx.is_playing(), "no old flash")
	await _close(scene)
