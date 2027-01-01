extends TestCase

## The first mission (App/Lesson): the rules of the duel, Masha's moves, and the whole mission on the
## real table scene without a server.

const SCENE := "res://src/game/scenes/lesson/lesson.tscn"
const PLAYER := LessonDuel.PLAYER
const MASHA := LessonDuel.MASHA
const JACK := 9
const QUEEN := 10
const KING := 11
const ACE := 12
## One mission may not take longer than this at `SPEED` (real seconds).
const LIMIT_SEC := 60.0
const SPEED := 8.0


func _duel() -> LessonDuel:
	return LessonDuel.new(load("res://src/game/scenes/lesson/duel.tres"))


## A deal in the middle: these hands, no deck; the ranks missing from them are burned by `burnt`.
func _endgame(own: Array, hers: Array, actor: int, burnt: Array = [[], []]) -> LessonDuel:
	var duel := _duel()
	duel.hands = [own.duplicate(), hers.duplicate()] as Array[Array]
	duel.minus = [burnt[0].duplicate(), burnt[1].duplicate()] as Array[Array]
	duel.deck = []
	duel.actor = actor
	return duel


func _whole(duel: LessonDuel) -> Array:
	var all: Array = duel.deck + duel.pile + duel.hands[PLAYER] + duel.hands[MASHA]
	for rank in duel.burned():
		for suit in 4:
			all.append(rank * 4 + suit)
	all.sort()
	return all


func _kinds(events: Array) -> Array:
	return events.map(func(event: Dictionary) -> String: return event["t"])


func test_deal_is_fair_and_full() -> void:
	var rng := RandomNumberGenerator.new()
	for deal_seed in 50:
		rng.seed = deal_seed
		var duel := _duel()
		var sure := [44, 45, 46] if deal_seed % 2 == 0 else []
		var opens := deal_seed % 3 % 2
		var events := duel.start(duel.shuffled_deck(rng, opens, sure), opens)
		expect_eq(_whole(duel), range(36, 52), "jacks to aces, every card once")
		expect_eq([duel.hands[PLAYER].size(), duel.hands[MASHA].size(), duel.deck.size()], [7, 7, 2], "seven each, two in the deck")
		expect(sure.all(duel.hands[PLAYER].has), "the player holds the promised cards")
		expect(not _kinds(events).has("four"), "no four in the opening hands")
		var draws := events.filter(func(event: Dictionary) -> bool: return event["t"] == "draw")
		expect_eq(draws.size(), 14, "one card at a time")
		for i in draws.size():
			expect_eq(draws[i]["seat"], opens if i % 2 == 0 else LessonDuel.other(opens), "in turn from the opener")
		expect_eq(events[1]["seat"], opens, "who opens draws first")
		for event in events:
			expect(not event.has("cards") or event["seat"] == PLAYER, "Masha's cards stay hidden")


func test_lie_and_truth_send_the_pile() -> void:
	var duel := _endgame([44, 45, 46, 36], [40, 41, 47, 37, 48], MASHA)
	duel.play(MASHA, [40, 41], KING, "Два короля!")
	expect_eq(duel.view()["deal"]["line"], "Два короля!", "her words travel to the table")
	duel.check(PLAYER, 0, "", "Попалась!")
	expect_eq([duel.reveal["truth"], duel.reveal["loser"]], [false, MASHA], "the liar pays")
	duel.settle()
	expect_eq(duel.hands[MASHA].size(), 5, "she takes the pile")
	expect_eq(duel.actor, PLAYER, "who caught a lie opens the next round")
	duel.play(PLAYER, [44], KING)
	duel.play(MASHA, [47], KING)
	duel.check(PLAYER, 0)
	expect_eq([duel.reveal["truth"], duel.reveal["loser"]], [true, PLAYER], "a wrong doubt costs the pile")
	var events := duel.settle()
	expect(_kinds(events).has("four"), "four kings together burn")
	expect_eq(duel.minus[PLAYER], [KING], "as a minus of who collected them")
	expect_eq(duel.view()["seats"][PLAYER]["minus"], [KING], "the badge shows it")
	expect_eq(duel.actor, MASHA, "after the truth the next one opens")


func test_refused_moves_change_nothing() -> void:
	var duel := _endgame([44, 45], [40, 41, 47], PLAYER, [[], [ACE]])
	expect_eq(duel.play_error(MASHA, [40], KING), "not_your_turn", "not her turn")
	expect_eq(duel.play_error(PLAYER, [], KING), "no_cards", "an empty move")
	expect_eq(duel.play_error(PLAYER, [40], KING), "card_not_in_hand", "somebody else's card")
	expect_eq(duel.play_error(PLAYER, [44, 44], KING), "card_not_in_hand", "the same card twice")
	expect_eq(duel.play_error(PLAYER, [44], ACE), "dead_rank", "a burned rank")
	expect_eq(duel.play_error(PLAYER, [44], 3), "bad_rank", "a rank out of this deck")
	expect_eq(duel.check_error(PLAYER, 0), "bad_phase", "nothing to open yet")
	expect(duel.play(PLAYER, [44], ACE).is_empty() and duel.hands[PLAYER] == [44, 45], "nothing has moved")
	duel.play(PLAYER, [44, 45], KING)
	expect(duel.view()["deal"]["mandatory"], "the last cards must be checked")
	expect_eq(duel.play_error(MASHA, [47], KING), "must_check", "no transfer over them")
	expect_eq(duel.check_error(MASHA, 2), "bad_pick", "there are two cards")


func test_last_honest_card_ends_the_deal() -> void:
	# One minus each and the last two ranks: the player's last card is true, Masha burns the rest.
	var duel := _endgame([48], [49, 50, 51], PLAYER, [[KING, JACK], [QUEEN]])
	duel.play(PLAYER, [48], ACE)
	duel.check(MASHA, 0)
	var events := duel.settle()
	expect_eq(_kinds(events), ["collect", "four", "out", "out", "done"], "the deal is over")
	expect_eq([duel.minus[PLAYER].size(), duel.minus[MASHA].size()], [2, 2], "a tie by the minuses")
	expect_eq(duel.winner(), PLAYER, "who got rid of the cards first is above")
	expect_eq(duel.view()["phase"], "finished", "the table knows")
	# The same when Masha opened the round: laying the last card comes before burning the pile.
	duel = _endgame([48], [49, 50, 51], MASHA, [[KING, JACK], [QUEEN]])
	duel.play(MASHA, [49], ACE)
	duel.play(PLAYER, [48], ACE)
	duel.check(MASHA, 0)
	duel.settle()
	expect_eq(duel.winner(), PLAYER, "also in a round of hers")
	duel = _endgame([48], [49, 50, 51], PLAYER, [[KING, JACK, QUEEN], []])
	duel.play(PLAYER, [48], ACE)
	duel.check(MASHA, 0)
	duel.settle()
	expect_eq(duel.winner(), MASHA, "fewer minuses win")


func test_masha_plays_whole_deals_by_the_rules() -> void:
	var rng := RandomNumberGenerator.new()
	var moves := 0
	var wins := 0
	var deals := 300
	# The player lays as much as there is, Masha at most two cards.
	var player_cfg := LessonDuelConfig.new()
	player_cfg.most_cards = LessonDuel.FOUR + 1
	for deal_seed in deals:
		rng.seed = deal_seed
		var duel := _duel()
		duel.start(duel.shuffled_deck(rng, MASHA), MASHA)
		var steps := 0
		while not duel.finished() and steps < 500:
			steps += 1
			if duel.phase == "reveal":
				duel.settle()
				expect_eq(_whole(duel), range(36, 52), "deal %d: no card lost or doubled" % deal_seed)
				continue
			var seat := duel.actor
			moves += int(seat == PLAYER)
			var move := MashaBot.decide(duel.seat_view(seat), player_cfg if seat == PLAYER else duel.cfg, rng)
			var events := duel.check(seat, move["pick"]) if move.has("pick") else duel.play(seat, move["cards"], move["rank"])
			if events.is_empty():
				expect(false, "deal %d: refused %s" % [deal_seed, move])
				break
		expect(duel.finished(), "deal %d comes to an end" % deal_seed)
		expect_eq(duel.burned().size(), 4, "every rank burned")
		wins += int(duel.winner() == PLAYER)
	var mean := float(moves) / deals
	expect(mean > 4.0 and mean < 11.0, "a short game: %.1f moves of the player" % mean)
	expect(wins > deals * 0.5 and wins < deals * 0.8, "a gentle rival: %d of %d" % [wins, deals])


func test_masha_sees_only_her_own_cards() -> void:
	var duel := _endgame([44, 45, 46], [40, 41, 47], PLAYER)
	duel.play(PLAYER, [44], KING)
	var seen := duel.seat_view(MASHA)
	expect_eq(seen["hand"], [40, 41, 47], "her hand")
	expect(not str(seen).contains("44") and not str(seen).contains("46"), "neither the packet nor the player's hand")


## The missions of a few players from the first plate to the last, rematches included.
func test_mission_plays_without_a_server() -> void:
	for game_seed in [3, 8, 34]:
		await _play_mission(game_seed)


func _play_mission(game_seed: int) -> void:
	var lesson: Node = load(SCENE).instantiate()
	var table: Node = load("res://src/game/scenes/table/table.tscn").instantiate()
	lesson.game_seed = game_seed
	tree.root.add_child(lesson)
	lesson.initialize({})
	lesson.add_child(table)
	table.initialize({})
	var rng := RandomNumberGenerator.new()
	rng.seed = game_seed
	var titles: Array[String] = []
	var done := [0]
	var ended := false
	lesson.plate.ev_shown.connect(func() -> void: titles.append(lesson.plate.title_label.text))
	var on_done := func() -> void: done[0] += 1
	lesson.online_events.ev_lesson_done.connect(on_done)
	var first_move := true
	var started := Time.get_ticks_msec()
	Engine.time_scale = SPEED
	while not ended and Time.get_ticks_msec() - started < LIMIT_SEC * 1000.0:
		if lesson.plate.is_open():
			if lesson.plate._ready_to_close and lesson.plate.actions.visible:
				ended = lesson.plate._plate == lesson.win_plate
				if not ended:
					lesson.plate.action_button.pressed.emit()
		elif table._my_turn():
			if first_move:
				first_move = false
				expect_eq(titles, ["Обмани меня!"] as Array[String], "one plate before the first choice")
				expect(table._can_check() and table._can_select(), "both ways are open at once")
				expect(table.lesson_cue.visible, "Masha asks")
				await _hear_first_phrases(lesson, table)
				expect_eq(table._seat_nodes.size(), 1, "one opponent")
			_move(table, lesson._duel, rng)
		await tree.process_frame
	Engine.time_scale = 1.0
	expect(ended, "seed %d: the player wins sooner or later" % game_seed)
	expect(done[0] >= 1, "the profile hears about the first finished deal")
	var brief := titles.filter(func(title: String) -> bool: return not title in ["Обмани меня!", "Победа твоя!", "Моя взяла!"])
	for title: String in brief:
		expect_eq(titles.count(title), 1, "«%s» is told once" % title)
	expect(brief.size() >= 3, "the rules are told on the way: %s" % [titles])
	lesson.online_events.ev_lesson_done.disconnect(on_done)
	table.deinit()
	lesson.deinit()
	lesson.queue_free()
	await tree.process_frame


## The first choice is explained phrase by phrase: the light goes from the packet to the kings of the
## hand, then the whole table is bright; the player may move all the time.
func _hear_first_phrases(lesson: Node, table: Node) -> void:
	var cue: LessonCue = table.lesson_cue
	var lights: Array[String] = []
	for step: Dictionary in lesson.first_steps:
		await _until(func() -> bool: return cue.current().get("text", "") == step["text"])
		expect_eq(cue.current().get("text", ""), step["text"], "her phrases in turn")
		lights.append(cue.light())
		expect(table._can_check() and table._can_select(), "no phrase holds the player back")
		expect_eq(cue._dimmed, not cue.light().is_empty(), "the table is dim only around a lit thing")
	expect_eq(lights, ["packet", "hand"] as Array[String], "check first, then more kings")
	await _until(func() -> bool: return cue.light().is_empty())
	expect(not cue._dimmed, "then the whole table is bright")
	expect_eq(cue._said.keys(), ["packet", "hand"], "and both phrases stay")


func _until(ready: Callable) -> void:
	var started := Time.get_ticks_msec()
	while not ready.call() and Time.get_ticks_msec() - started < 5000:
		await tree.process_frame


## The table of the mission with Masha's phrases on a screen of this size.
func _table_with_words(phase: String, steps: Array, screen := Vector2i(720, 1560)) -> Node:
	var viewport := SubViewport.new()
	viewport.size = screen
	tree.root.add_child(viewport)
	var duel := LessonDuel.new(load("res://src/game/scenes/lesson/duel.tres"))
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	var opens := LessonDuel.PLAYER if phase == "open" else LessonDuel.MASHA
	duel.start(duel.shuffled_deck(rng, opens, [44, 45, 46]), opens)
	if phase == "reply":
		duel.play(LessonDuel.MASHA, duel.hands[LessonDuel.MASHA].slice(0, 2), 11)
	var data := duel.view()
	data["lesson"] = {"ask": true, "cue": steps, "ranks": [9, 10, 11, 12], "pace": 1.7}
	var table: Node = load("res://src/game/scenes/table/table.tscn").instantiate()
	table.demo_view = TableView.new()
	table.demo_view.data = data
	table.table_view.entrance_events = []
	viewport.add_child(table)
	table.initialize(table._default_data())
	await tree.process_frame
	return table


func _close(table: Node) -> void:
	table.deinit()
	table.get_parent().queue_free()
	await tree.process_frame


## The phrases pop by their things and stay; none lies on another one, on cards or beyond the screen.
func test_phrases_stay_by_their_things() -> void:
	var lesson: Node = load("res://src/game/scenes/lesson/lesson.tscn").instantiate()
	var asked := {"reply": lesson.first_steps, "open": lesson.open_steps}
	lesson.free()
	for screen: Vector2i in [Vector2i(720, 1560), Vector2i(720, 1352), Vector2i(720, 1280), Vector2i(960, 1280), Vector2i(2048, 1280)]:
		for phase: String in asked:
			var table: Node = await _table_with_words(phase, asked[phase], screen)
			var cue: LessonCue = table.lesson_cue
			await tree.create_timer(0.3).timeout
			while not cue.light().is_empty():
				cue._next()
			await tree.create_timer(0.5).timeout
			var where := "%s %s" % [screen, phase]
			var cards: Array[Rect2] = [table._bounds(table.hand.fan.get_children()), table._bounds(table.trick.backs.get_children())]
			for node: TableSeat in table._seat_nodes.values():
				cards.append(node.portrait_rect_global())
			var boxes: Array[Rect2] = []
			for step: Dictionary in asked[phase]:
				var cloud: HintCloud = cue._clouds[step["at"]]
				expect_eq(cloud.label.text.replace("\n", " "), str(step["text"]).replace("\n", " "), "the phrase is still there")
				expect(cloud.modulate.a > 0.9, "%s: «%s» in sight" % [where, step["text"]])
				boxes.append(cloud.get_global_rect())
			for i in boxes.size():
				expect(Rect2(Vector2.ZERO, screen).encloses(boxes[i]), "%s: phrase %d on screen %s" % [where, i, boxes[i]])
				for card: Rect2 in cards:
					expect(not boxes[i].intersects(card), "%s: phrase %d off the cards and her portrait" % [where, i])
				for j in i:
					expect(not boxes[i].intersects(boxes[j]), "%s: phrases %d and %d apart" % [where, i, j])
			await _close(table)


## The player who moves at once is not made to listen.
func test_a_move_ends_the_phrases() -> void:
	var steps := [{"text": "Раз", "light": "packet", "at": "packet"}, {"text": "Два", "light": "hand", "at": "hand"}]
	var table: Node = await _table_with_words("reply", steps)
	var cue: LessonCue = table.lesson_cue
	expect_eq([cue.packet_cloud.label.text, cue._dimmed], ["Раз", true], "the first phrase over a dimmed table")
	expect(table.trick.check_light.target > 0.0 and table.hand_turn_light.target == 0.0, "only the packet is lit")
	table._selected.assign([44])
	table._render_controls()
	expect_eq([cue._said.keys(), cue.light(), cue._dimmed], [[], "", false], "the choice is made: no more words, full light")
	await _close(table)


## Chosen cards lead on to their name: the words over the hand leave, the next ones are about the ranks.
func test_chosen_cards_lead_to_their_name() -> void:
	var steps := [{"text": "Раз", "light": "hand", "at": "hand"}, {"text": "Два", "light": "picker", "at": "picker"}]
	var table: Node = await _table_with_words("open", steps)
	var cue: LessonCue = table.lesson_cue
	expect_eq(cue._said.keys(), ["hand"], "choose first")
	table._selected.assign([44])
	table._render_controls()
	expect_eq([cue.light(), cue._said.keys()], ["picker", ["picker"]], "then name them")
	table._claim = 11
	table._render_controls()
	expect_eq([cue.light(), cue._said.keys()], ["", []], "nothing is left to tell")
	await _close(table)


## A four is shown by its cards, and the last plate offers three ways on.
func test_plates_draw_cards_and_offer_three_answers() -> void:
	var plate: ComicPlate = load("res://src/ui/overlays/comic_plate/comic_plate.tscn").instantiate()
	tree.root.add_child(plate)
	plate.open(load("res://src/game/scenes/lesson/plates/her_four.tres"), {"cards": [{"card": 44}, {"card": 45}, {"claim": KING}], "sum": "= −1"})
	expect(plate.picture_row.visible and plate.sum_label.text == "= −1", "cards and their price")
	expect_eq(plate.cards_box.get_children().map(func(card: PlateCard) -> bool: return card.face.visible), [true, true, false], "faces and a closed card")
	expect(not plate.actions.visible, "goes by itself")
	for content: String in ["win", "lose"]:
		plate.open(load("res://src/game/scenes/lesson/plates/%s.tres" % content))
		expect(not plate.picture_row.visible, "no cards of the last plate")
		var answers := [plate.action_button, plate.second_button, plate.third_button]
		expect(answers.all(func(button: Button) -> bool: return button.visible), "again, to a table, to the menu")
	plate.queue_free()
	await tree.process_frame


## Any legal move through the table's own controls.
func _move(table: Node, duel: LessonDuel, rng: RandomNumberGenerator) -> void:
	if table._can_check() and (duel.mandatory() or rng.randf() < 0.5):
		table._on_pick(rng.randi_range(0, duel.packet.size() - 1))
		return
	var live: Array = duel.cfg.ranks.filter(func(rank: int) -> bool: return not duel.burned().has(rank))
	table._selected.assign([duel.hands[PLAYER][rng.randi_range(0, duel.hands[PLAYER].size() - 1)]])
	table._claim = live[rng.randi_range(0, live.size() - 1)]
	table._submit_play()


func test_refused_move_comes_back_as_an_error() -> void:
	var lesson: Node = load(SCENE).instantiate()
	tree.root.add_child(lesson)
	lesson.initialize({})
	var errors: Array[String] = []
	var on_error := func(code: String) -> void: errors.append(code)
	lesson.match_events.ev_error.connect(on_error)
	lesson.match_events.ev_intent.emit(MatchOps.CHECK, {"index": 0})
	expect_eq(errors, ["not_your_turn"] as Array[String], "too early")
	lesson.on_event("ev.join_match", {})
	lesson.match_events.ev_intent.emit(MatchOps.CHECK, {"index": 0})
	expect_eq(errors.size(), 1, "an accepted invite silences the mission")
	lesson.match_events.ev_error.disconnect(on_error)
	lesson.deinit()
	lesson.queue_free()
	await tree.process_frame


## The mission is a branch of its own: it closes the lobby, brings its own table and is closed by any
## other screen.
func test_lesson_is_its_own_hfsm_branch() -> void:
	var file := FileAccess.get_file_as_string("res://src/game/hfsm/app_hfsm.json")
	var app: Dictionary = JSON.parse_string(file)["App"]["states"]
	var lesson: Dictionary = app["Lesson"]
	expect_eq(lesson["enter"], ["ev.start_lesson"], "opened by its own event")
	expect(app["Lobby"]["leave"].has("ev.start_lesson"), "the lobby gives way")
	expect_eq(lesson["states"]["LessonTable"]["scene"]["id"], "table", "the table lives inside the branch")
	for event in app["Table"]["enter"] + app["Lobby"]["enter"] + app["Room"]["enter"] + app["Search"]["enter"] + app["Result"]["enter"]:
		expect(lesson["leave"].has(event), "%s closes the lesson" % event)
