extends TestCase

## The staged first mission (App/Lesson): the puppet table, and the whole play on the real table
## scene without a server.

const LessonScript := preload("res://src/game/scenes/lesson/lesson.gd")
## A played-out mission may not take longer than this at `RUSH` (real seconds).
const LIMIT_SEC := 60.0


func _all_cards(stage: LessonStage) -> Array:
	var all: Array = stage.deck + stage.pile
	for hand in stage.hands:
		all.append_array(hand)
	return all


func _no_fours(stage: LessonStage, when: String) -> void:
	for seat in stage.hands.size():
		for rank in Cards.RANK_COUNT:
			var same: Array = stage.hands[seat].filter(func(card: int) -> bool: return Cards.rank_of(card) == rank)
			expect(same.size() < 4, "%s: seat %d holds no four of rank %d" % [when, seat, rank])


func test_first_act_adds_up() -> void:
	var stage := LessonStage.new()
	stage.deal(LessonScript.FIRST_HANDS, LessonScript.FIRST_DECK, LessonScript.MASHA)
	var all := _all_cards(stage)
	all.sort()
	expect_eq(all, range(52), "a full deck, every card once")
	for card in LessonScript.MASHA_KINGS:
		expect(Cards.rank_of(card) != LessonScript.KINGS, "any card of Masha's packet catches her")
	stage.play(LessonScript.MASHA, LessonScript.MASHA_KINGS, LessonScript.KINGS)
	expect_eq(stage.actor, LessonStage.PLAYER, "Masha plays to the player")
	stage.check(LessonStage.PLAYER, 1)
	expect_eq(stage.reveal["loser"], LessonScript.MASHA, "the liar takes the pile")
	stage.settle()
	expect_eq(stage.actor, LessonStage.PLAYER, "who caught a lie opens the next round")
	expect_eq(stage.hands[LessonStage.PLAYER].size(), LessonStage.HAND_SIZE, "a full hand before the big lie")
	_no_fours(stage, "after the first check")
	var jacks: Array = LessonScript.FIVE_JACKS.filter(func(card: int) -> bool: return Cards.rank_of(card) == LessonScript.JACKS)
	expect_eq(jacks, [LessonScript.REAL_JACK], "one real jack of five: 20 %")
	stage.play(LessonStage.PLAYER, LessonScript.FIVE_JACKS, LessonScript.JACKS)
	expect_eq(stage.actor, LessonScript.IRA, "Ira answers the player")
	stage.check(LessonScript.IRA, stage.packet.find(LessonScript.REAL_JACK))
	expect(stage.reveal["truth"], "the jack is pulled")
	expect_eq(stage.reveal["loser"], LessonScript.IRA, "the doubter takes the packet")
	stage.settle()
	expect_eq(stage.hands[LessonStage.PLAYER].size(), LessonStage.HAND_SIZE, "the player refills")
	_no_fours(stage, "after the big lie")


func test_finale_adds_up() -> void:
	var stage := LessonStage.new()
	stage.place(LessonScript.LAST_HANDS, LessonScript.LAST_MINUS, [], LessonScript.MASHA)
	var all := _all_cards(stage)
	for rank in stage.burned():
		for suit in 4:
			all.append(rank * 4 + suit)
	all.sort()
	expect_eq(all, range(52), "hands and burned fours make a full deck")
	_no_fours(stage, "at midnight")
	expect(stage.minus[LessonStage.PLAYER].is_empty(), "the player has the fewest minuses")
	var moves := [[16, 36], LessonScript.FIRST_BLUFF, [10, 37], [49], [21, 40], LessonScript.SECOND_BLUFF, [22], [17, 42], [45], LessonScript.TRUE_ACE]
	for i in moves.size():
		expect_eq(stage.actor, (LessonScript.MASHA + i) % 4, "move %d goes round the table" % i)
		var hand: Array = stage.hands[stage.actor]
		expect(moves[i].all(hand.has), "move %d: the cards are in the hand" % i)
		stage.play(stage.actor, moves[i], LessonScript.ACES)
	expect(stage.view()["deal"]["mandatory"], "the last card must be checked")
	stage.check(LessonScript.IRA, 0)
	expect(stage.reveal["truth"], "the last card is an honest ace")
	expect_eq(stage.reveal["count"], 17, "two rounds built a big pile")
	expect_eq((stage.view()["history"] as Array).size(), moves.size() + 1, "the log goes on with every move and the check")
	stage.settle(true)
	expect_eq(stage.view()["phase"], "finished", "the game is over")
	expect(stage.hands[LessonStage.PLAYER].is_empty(), "the player got rid of all cards")
	expect_eq(stage.minus[LessonScript.IRA], LessonScript.LAST_MINUS[LessonScript.IRA], "the big pile adds no four")


func test_hurried_moves_keep_the_deck_whole() -> void:
	for rush_seed in 20:
		var stage := LessonStage.new()
		var rng := RandomNumberGenerator.new()
		rng.seed = rush_seed
		stage.deal(LessonScript.FIRST_HANDS, LessonScript.FIRST_DECK, LessonScript.MASHA)
		for i in 60:
			expect(not stage.hurry(rng).is_empty(), "a hurried move always happens")
			if stage.phase == "open" and stage.hands.filter(func(hand: Array) -> bool: return not hand.is_empty()).size() < 2:
				break
		var all := _all_cards(stage)
		for rank in stage.burned():
			for suit in 4:
				all.append(rank * 4 + suit)
		all.sort()
		expect_eq(all, range(52), "seed %d: no card lost or doubled" % rush_seed)


## The mission from the first plate to the win, played by its own rules on the table scene.
func test_mission_plays_without_a_server() -> void:
	var lesson: Node = load("res://src/game/scenes/lesson/lesson.tscn").instantiate()
	var table: Node = load("res://src/game/scenes/table/table.tscn").instantiate()
	tree.root.add_child(lesson)
	lesson.initialize({})
	lesson.add_child(table)
	table.initialize({})
	var titles: Array[String] = []
	var done: Array = []
	var left: Array = []
	var cues: Array[String] = []
	var top_speed := [0.0]
	lesson.plate.ev_shown.connect(func() -> void: titles.append(lesson.plate.title_label.text))
	var on_done := func() -> void: done.append(true)
	lesson.online_events.ev_lesson_done.connect(on_done)
	table.lesson_cue.ev_shown.connect(func() -> void: cues.append(table.lesson_cue.label.text))
	var on_leave := func(window: String) -> void: left.append(window)
	lesson.match_events.ev_leave.connect(on_leave)
	var started := Time.get_ticks_msec()
	while done.is_empty() or lesson.plate.is_open() or titles.size() < 5:
		if Time.get_ticks_msec() - started > LIMIT_SEC * 1000.0:
			break
		if lesson.time_lapse.running():
			top_speed[0] = maxf(top_speed[0], Engine.time_scale)
		else:
			Engine.time_scale = 6.0
		if lesson.plate.is_open():
			lesson.plate.action_button.pressed.emit()
		elif table._can_check():
			table._on_pick(1)
		elif table._can_select() and not table._lesson_cards().is_empty():
			expect(table.hand.fan.get_children().any(func(face: CardFace) -> bool: return not face.disabled), "the asked cards can be tapped")
			table._selected.assign(table._lesson_cards())
			table._claim = LessonScript.JACKS
			table._submit_play()
		await tree.process_frame
	Engine.time_scale = 1.0
	expect_eq(titles, ["Избавься\nот всех карт!", "Ври по-крупному!", "Вот это удача!", "Это финал!", "Входишь во вкус!"], "the plates in order")
	expect_eq(done.size(), 1, "the profile hears about the finished mission")
	expect(top_speed[0] > 8.0, "the evening really runs fast (×%.1f)" % top_speed[0])
	expect_eq(cues.size(), 8, "a caption per task, and who takes the cards after both checks")
	expect(not lesson.time_lapse.running(), "the clock is gone")
	var story := "\n".join(table._history_lines())
	expect(story.contains("Вы переводите: Один туз") and story.contains("Ира открывает Т · правда · стопку забирает Ира"), "the log speaks proper Russian to the player")
	lesson.online_events.ev_lesson_done.disconnect(on_done)
	lesson.match_events.ev_leave.disconnect(on_leave)
	table.deinit()
	lesson.deinit()
	lesson.queue_free()
	await tree.process_frame
	expect_eq(Engine.time_scale, 1.0, "normal speed again")


func test_leaving_stops_the_play() -> void:
	var lesson: Node = load("res://src/game/scenes/lesson/lesson.tscn").instantiate()
	tree.root.add_child(lesson)
	lesson.initialize({})
	lesson.time_lapse.play()
	await tree.process_frame
	expect(Engine.time_scale > 1.0, "the race speeds the tree up")
	lesson.on_event("ev.join_match", {})
	await tree.process_frame
	expect(Engine.time_scale == 1.0 and not lesson.time_lapse.visible, "an accepted invite stops the race at once")
	lesson.time_lapse.play()
	await tree.process_frame
	lesson.deinit()
	lesson.queue_free()
	await tree.process_frame
	expect_eq(Engine.time_scale, 1.0, "leaving in the middle of the race restores the speed")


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
