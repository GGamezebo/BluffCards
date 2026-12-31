extends TestCase

## Every moment of the table sounds: each server event is replayed and the cues it played are recorded.

const PILE_MINE := [44, 45, 46, 47, 9, 10, 20, 30, 31, 40, 50]

## Cues played since the last `_heard.clear()`, with their step in a series.
var _heard: Array[SfxCue] = []
var _steps: Array[int] = []


func _open(entrance: Array = []) -> Node:
	var viewport := SubViewport.new()
	viewport.size = Vector2i(720, 1560)
	tree.root.add_child(viewport)
	var scene: Node = load("res://src/game/scenes/table/table.tscn").instantiate()
	scene.table_view.entrance_events = entrance.duplicate(true)
	_forget()
	scene.sfx.ev_played.connect(func(cue: SfxCue, step: int) -> void:
		_heard.append(cue)
		_steps.append(step))
	viewport.add_child(scene)
	scene.initialize(scene._default_data())
	for i in 8:
		await tree.process_frame
	return scene


func _close(scene: Node) -> void:
	scene.deinit()
	scene.get_parent().queue_free()
	await tree.process_frame


func _forget() -> void:
	_heard.clear()
	_steps.clear()


func _play(scene: Node, view: Dictionary, events: Array) -> void:
	_forget()
	scene.match_events.ev_view.emit(view.duplicate(true), events)
	var waited := 0.0
	while scene.get("_busy") and waited < 12.0:
		await tree.create_timer(0.1).timeout
		waited += 0.1


func _expect_heard(cue: SfxCue, what: String, times: int = -1) -> void:
	var count := _heard.count(cue)
	expect(count > 0 if times < 0 else count == times, "%s sounds (%d)" % [what, count])


func test_decided_place_after_exit_sounds_once_for_a_win() -> void:
	var scene := await _open()
	var view: Dictionary = scene.demo_view.data.duplicate(true)
	view["seats"][0]["out"] = true
	view["seats"][0]["minus"] = []
	view["seats"][0]["cards"] = 0
	view["hand"] = []
	view["leave"] = "free"
	var dialog: ModalDialog = scene.watch_dialog
	var win: SfxCue = scene.sfx.cues.win
	await _play(scene, view, [])
	expect_eq(dialog.title_label.text, "Вы вышли из раздачи", "wait for server confirmation")
	_expect_heard(win, "uncertain place", 0)
	dialog.close()
	view["decided_place"] = 1
	await _play(scene, view, [])
	expect(dialog.visible and dialog.title_label.text == "Победа!", "confirmed later")
	expect(dialog.body_label.text.contains("1-е место без минусов") and dialog.body_label.text.contains("«Играх»"), "place and full results")
	expect(dialog.secondary_button.visible, "free exit remains available")
	_expect_heard(win, "first place", 1)
	dialog.close()
	await _play(scene, view, [])
	expect(not dialog.visible, "same snapshot stays dismissed")
	_expect_heard(win, "same place", 0)
	view["deal_no"] = 2
	view["decided_place"] = 2
	await _play(scene, view, [])
	expect(dialog.visible and dialog.body_label.text.contains("2-е место"), "another confirmed place")
	_expect_heard(win, "second place", 0)
	await _close(scene)


func test_lesson_caption_is_silent_and_allows_input() -> void:
	var scene := await _open()
	var cue: LessonCue = scene.lesson_cue
	expect(not cue.visible, "ordinary table has no lesson caption")
	var data: Dictionary = scene.demo_view.data.duplicate(true)
	data.merge({"kind": "lesson", "lesson": {"cue": [{"text": "Веришь?", "light": ""}], "ask": true}}, true)
	_forget()
	scene._apply(data)
	expect(cue.visible, "the caption appears")
	for part: Control in [cue, cue.plate, cue.dim]:
		expect_eq(part.mouse_filter, Control.MOUSE_FILTER_IGNORE, "%s lets taps through" % part.name)
	scene._render_controls()
	_expect_heard(scene.sfx.cues.my_turn, "the turn itself sounds, not its caption", 0)
	scene._on_pick(0)
	await tree.create_timer(cue.plate.fade_sec + 0.1).timeout
	expect_eq(cue.plate.modulate.a, 0.0, "clear before the reveal")
	await _close(scene)


func test_every_cue_has_recordings() -> void:
	var cues := load("res://src/game/scenes/table/table_sfx_cues.tres") as TableSfxCues
	for property in cues.get_property_list():
		if not (int(property["usage"]) & PROPERTY_USAGE_SCRIPT_VARIABLE):
			continue
		var value: Variant = cues.get(property["name"])
		var all: Array = value.values() if value is Dictionary else (value if value is Array else [value])
		if value is int or value is float:
			continue
		for cue: SfxCue in all:
			expect(cue != null and not cue.takes.is_empty() and not cue.takes.has(null), "%s has its recordings" % property["name"])
	for kind: StringName in [TableMotion.PLAY, TableMotion.DRAW, TableMotion.DRAW_OWN, TableMotion.COLLECT, TableMotion.COLLECT_OWN]:
		expect(cues.card_left.has(kind) and cues.card_landed.has(kind), "flights of %s sound at both ends" % kind)
	expect(cues.card_landed.has(TableMotion.STACK), "the old packet sounds on the pile")
	expect_eq(cues.throw_hits.size(), (load("res://src/common/reactions/reaction_set.tres") as ReactionSet).throw_looks.size(), "every throw has its hit")


func test_throw_sounds_on_leaving_and_landing() -> void:
	var scene: Node = await _open()
	var cues: TableSfxCues = scene.sfx.cues
	var seat: int = scene._seat_nodes.keys()[0]
	_forget()
	scene._on_reaction({"seat": seat, "kind": "throw", "id": 2, "target": scene.table_view.own_seat()})
	_expect_heard(cues.throw_launch, "the throw leaving", 1)
	expect(not _heard.has(cues.throw_hits[2]), "no hit before it lands")
	await tree.create_timer(scene.reaction_fx.feel().throw_sec + 0.3).timeout
	_expect_heard(cues.throw_hits[2], "the egg landing", 1)
	_forget()
	scene._on_reaction({"seat": seat, "kind": "emoji", "id": 0, "target": -1})
	_expect_heard(cues.reaction, "an emotion", 1)
	await _close(scene)


func test_own_bonus_chimes_and_its_chips_land() -> void:
	var scene: Node = await _open()
	var cues: TableSfxCues = scene.sfx.cues
	await _play(scene, scene.demo_view.data, [{"t": "award", "seat": 0, "no": 1, "awards": [{"id": "lens", "count": 1, "coins": 1}]}])
	await tree.create_timer(1.3).timeout
	_expect_heard(cues.award, "the chime of a bonus", 1)
	_expect_heard(cues.award_landed, "each of its chips", scene.award_fx.chips.size())
	await _close(scene)


func test_deal_shuffles_and_runs_up() -> void:
	var scene := await _open([
		{"t": "deal", "seat": -1, "count": 1},
		{"t": "draw", "seat": 1, "count": 3},
		{"t": "draw", "seat": 0, "count": 7, "cards": [8, 17, 27, 34, 38, 43, 48]},
		{"t": "turn", "seat": -1, "to": 0},
	])
	var waited := 0.0
	while scene.get("_busy") and waited < 12.0:
		await tree.create_timer(0.1).timeout
		waited += 0.1
	var cues: TableSfxCues = scene.sfx.cues
	_expect_heard(cues.shuffle, "the shuffle", 1)
	_expect_heard(cues.card_left[TableMotion.DRAW], "a card dealt to an opponent")
	_expect_heard(cues.card_landed[TableMotion.DRAW], "an opponent's card landing")
	_expect_heard(cues.card_landed[TableMotion.DRAW_OWN], "every own card landing", 7)
	var own: Array[int] = []
	for i in _heard.size():
		if _heard[i] == cues.card_landed[TableMotion.DRAW_OWN]:
			own.append(_steps[i])
	expect_eq(own, [0, 1, 2, 3, 4, 5, 6] as Array[int], "own cards climb one step each")
	_expect_heard(cues.my_turn, "my turn", 1)
	await _close(scene)


func test_choosing_cards_climbs_and_returns() -> void:
	var scene := await _open()
	var viewport := scene.get_parent() as SubViewport
	var hand := scene.hand as HandView
	var cues: TableSfxCues = scene.sfx.cues
	_forget()
	for index in [0, 1, 1]:
		var card := hand.fan.get_child(index) as CardFace
		var point := card.corner_suit.get_global_transform() * (card.corner_suit.size * 0.5)
		for pressed in [true, false]:
			var event := InputEventMouseButton.new()
			event.button_index = MOUSE_BUTTON_LEFT
			event.pressed = pressed
			event.position = point
			viewport.push_input(event, true)
	expect_eq(_heard, [cues.card_chosen, cues.card_chosen, cues.card_returned] as Array[SfxCue], "two cards up, one back")
	expect_eq(_steps, [0, 1, 1] as Array[int], "the next chosen card sounds higher")
	await _close(scene)


func test_opponent_checks_my_packet() -> void:
	for truth in [true, false]:
		var scene := await _open()
		var cues: TableSfxCues = scene.sfx.cues
		var view: Dictionary = scene.demo_view.data.duplicate(true)
		view.deal.last = 0
		view.deal.actor = 1
		await _play(scene, view, [])
		var reveal := {"card": 45 if truth else 2, "truth": truth, "checker": 1,
			"loser": 1 if truth else 0, "count": 11, "rank": 11}
		view.deal.phase = "reveal"
		view.deal.reveal = reveal
		await _play(scene, view, [reveal.merged({"t": "reveal", "seat": 1})])
		_expect_heard(cues.card_hovered, "a single soft brush as the opponent draws", 1)
		_expect_heard(cues.token_left[&"reveal"], "no chip toss over the brush", 0)
		_expect_heard(cues.card_flipped, "one flip after the draw", 1)
		var halo := (scene.trick as TrickView).flip_light
		expect(halo.visible, "the verdict stays lit after the flip")
		if truth:
			expect(halo.tint().is_equal_approx(Color.WHITE) and halo.self_modulate.a > halo.CARD_POWER, "my true claim shines white")
		else:
			expect(halo.tint().is_equal_approx(Color("#ff3832")), "my caught bluff glows red")
		_expect_heard(cues.bluff, "success when my true claim survives", 1 if truth else 0)
		_expect_heard(cues.truth, "failure when my bluff is caught", 0 if truth else 1)
		await _close(scene)


func test_play_check_collect_and_four() -> void:
	var scene := await _open()
	var cues: TableSfxCues = scene.sfx.cues
	var view: Dictionary = scene.demo_view.data.duplicate(true)
	view["hand"] = [34, 38, 43, 48]
	view["seats"][0]["cards"] = 4
	view["deal"]["last"] = 0
	view["deal"]["actor"] = 1
	view["deal"]["pile"] = 14
	await _play(scene, view, [{"t": "play", "seat": 0, "count": 3, "cards": [8, 17, 27], "rank": 11}, {"t": "turn", "seat": 0, "to": 1}])
	_expect_heard(cues.card_landed[TableMotion.PLAY], "every played card landing", 3)
	_expect_heard(cues.card_left[TableMotion.PLAY], "played cards leaving")
	_expect_heard(cues.card_landed[TableMotion.STACK], "the old packet on the pile")
	_expect_heard(cues.transfer, "one handoff per packet", 1)
	_expect_heard(cues.hand_closed, "the hand closing up", 1)
	_expect_heard(cues.token_landed[&"turn"], "the turn chip", 1)
	_expect_heard(cues.my_turn, "somebody else's turn is no call", 0)
	view["deal"]["phase"] = "reveal"
	view["deal"]["reveal"] = {"card": 45, "truth": true, "checker": 0, "loser": 0, "count": 11}
	await _play(scene, view, [{"t": "reveal", "seat": 0, "card": 45, "truth": true, "loser": 0, "count": 11, "rank": 11}])
	_expect_heard(cues.token_left[&"reveal"], "the check chip tossed", 1)
	_expect_heard(cues.token_landed[&"reveal"], "the check chip laid", 1)
	_expect_heard(cues.card_flipped, "the opened card", 1)
	_expect_heard(cues.truth, "the truth", 1)
	_expect_heard(cues.bluff, "no bluff", 0)
	var hand: Array = [34, 38, 43, 48, 9, 10, 20, 30, 31, 40, 50]
	view["hand"] = hand
	view["seats"][0]["cards"] = hand.size()
	view["deal"]["phase"] = "open"
	view["deal"]["reveal"] = null
	view["deal"]["pile"] = 0
	view["deal"]["packet"] = 0
	await _play(scene, view, [
		{"t": "collect", "seat": 0, "count": 11, "cards": PILE_MINE},
		{"t": "four", "seat": 0, "rank": 11, "count": 4, "cards": [44, 45, 46, 47]},
	])
	_expect_heard(cues.card_landed[TableMotion.COLLECT_OWN], "taken cards landing")
	if 11 >= int(scene.big_pile):
		_expect_heard(cues.avalanche, "a big pile raked in", 1)
		_expect_heard(cues.avalanche_landed, "a big pile dropping", 1)
	_expect_heard(cues.four_gathered, "each card of the four", 4)
	_expect_heard(cues.four_news, "the four standing open", 1)
	_expect_heard(cues.four_folded, "the four folding", 1)
	_expect_heard(cues.four_left, "the four leaving", 1)
	_expect_heard(cues.four_stored, "the four stored", 1)
	_expect_heard(cues.four_penalty, "the four's minus landing", 1)
	await _close(scene)


func test_last_cards_out_bluff_and_small_pile() -> void:
	var scene := await _open()
	var cues: TableSfxCues = scene.sfx.cues
	var view: Dictionary = scene.demo_view.data.duplicate(true)
	view["seats"][3]["cards"] = 0
	view["deal"]["last"] = 3
	view["deal"]["actor"] = 0
	var count := int(scene.demo_view.data["seats"][3]["cards"])
	await _play(scene, view, [{"t": "play", "seat": 3, "count": count, "rank": 11}, {"t": "turn", "seat": 3, "to": 0}])
	_expect_heard(cues.last_cards, "the last cards", 1)
	_expect_heard(cues.my_turn, "my turn after it", 1)
	await _play(scene, view, [{"t": "out", "seat": 3}])
	_expect_heard(cues.player_out, "a player leaving the deal", 1)
	view["deal"]["phase"] = "reveal"
	view["deal"]["reveal"] = {"card": 2, "truth": false, "checker": 0, "loser": 1, "count": 3}
	await _play(scene, view, [{"t": "reveal", "seat": 0, "card": 2, "truth": false, "loser": 1, "count": 3, "rank": 11}])
	_expect_heard(cues.bluff, "the bluff", 1)
	_expect_heard(cues.truth, "no truth", 0)
	view["deal"]["phase"] = "open"
	view["deal"]["reveal"] = null
	await _play(scene, view, [{"t": "collect", "seat": 1, "count": 3}, {"t": "deal", "seat": -1, "count": 2}, {"t": "draw", "seat": 1, "count": 1}])
	_expect_heard(cues.card_landed[TableMotion.COLLECT], "an opponent's taken cards")
	_expect_heard(cues.avalanche, "a small pile is no avalanche", 0)
	_expect_heard(cues.shuffle, "the next deal's shuffle", 1)
	await _close(scene)


func test_music_follows_displayed_hand_reveal_and_departure() -> void:
	var music := preload("res://src/game/scenes/app_root/night_table.tscn").instantiate() as AudioStreamPlayer
	tree.root.add_child(music)
	var scene := await _open()
	var view: Dictionary = scene.demo_view.data.duplicate(true)
	var seat: Dictionary = view.seats[int(view.me)]
	view.hand = view.hand.slice(0, 2)
	await _play(scene, view, [])
	expect_eq(music.get("mode"), 1, "two local cards")
	var timer := music.get_node("Reveal") as Timer
	var order: Array[String] = []
	var on_reveal := func() -> void: order.append("music")
	scene.music_events.ev_music_reveal.connect(on_reveal)
	scene.trick.ev_card_flipped.connect(func() -> void: order.append("flip"))
	view.deal.phase = "reveal"
	view.deal.reveal = {"card": 45, "truth": true, "checker": 0, "loser": 0, "count": 11}
	await _play(scene, view, [view.deal.reveal.merged({"t": "reveal", "seat": 0, "rank": 11})])
	scene.music_events.ev_music_reveal.disconnect(on_reveal)
	expect_eq(order, ["music", "flip"], "music softens before the card turns")
	seat.out = true
	view.hand = []
	await _play(scene, view, [])
	expect_eq(music.get("mode"), 2, "out of the deal")
	seat.out = false
	view.own = view.me
	view.me = -1
	await _play(scene, view, [])
	expect_eq(music.get("mode"), 2, "spectator")
	await _close(scene)
	expect(timer.is_stopped() and music.playing, "leaving cancels reveal without stopping music")
	expect_eq(music.get("mode"), 0, "normal mix outside the table")
	music.queue_free()
	await tree.process_frame


func test_countdown_ticks_once_a_second() -> void:
	var sfx := (load("res://src/game/scenes/table/table_sfx.tscn") as PackedScene).instantiate() as TableSfx
	tree.root.add_child(sfx)
	_forget()
	sfx.ev_played.connect(func(cue: SfxCue, step: int) -> void:
		_heard.append(cue)
		_steps.append(step))
	for seconds in [7, 6, 5, 5, 5, 4, 3, 3, 2, 1, 0, 0]:
		sfx.time_left(seconds)
	expect_eq(_steps, [0, 1, 2, 3, 4] as Array[int], "the last five seconds tick once each, higher every time")
	sfx.queue_free()
	await tree.process_frame
