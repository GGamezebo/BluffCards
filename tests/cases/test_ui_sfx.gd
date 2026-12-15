extends TestCase

## UI sounds: a press sounds by the button's look, dialogs slide in and out, hand cards flick.

const CUES := "res://src/features/sfx/ui_sfx_cues.tres"


func test_press_cue_follows_the_look() -> void:
	var cues := load(CUES) as UiSfxCues
	var main := cues.press_cue(&"NoirGoldButton")
	expect(main != cues.press_default and main != cues.press_cue(&"NoirTab"), "the main action has its own sound")
	expect_eq(cues.press_cue(&"NoirTab"), cues.press_cue(&"NoirSegment"), "tabs and segments tick alike")
	expect_eq(cues.press_cue(&"NoirLineButton"), cues.press_default, "a look without an entry taps")
	expect_eq(cues.press_cue(&""), cues.press_default, "a button without a look taps")
	var theme := Theme.new()
	theme.set_type_variation(&"NoirGoldWide", &"NoirGoldButton")
	expect_eq(cues.press_cue(&"NoirGoldWide", theme), main, "a derived look sounds like its base")
	for look: StringName in cues.press_by_look:
		expect(ThemeDB.get_project_theme().is_type_variation(look, &"Button"), "cue look %s exists in the theme" % look)
		_expect_sounds(cues.press_by_look[look], look)
	for part: StringName in [&"press_default", &"dialog_open", &"dialog_close"]:
		_expect_sounds(cues.get(part), part)


func _expect_sounds(cue: SfxCue, what: String) -> void:
	expect(cue != null and not cue.takes.is_empty() and not cue.takes.has(null), "%s has its recordings" % what)


func test_buttons_and_dialogs_play_through_the_app_sound() -> void:
	var sfx := (load("res://src/features/sfx/ui_sfx.tscn") as PackedScene).instantiate() as UiSfx
	tree.root.add_child(sfx)
	var cues := load(CUES) as UiSfxCues
	var played: Array[SfxCue] = []
	sfx.ev_played.connect(func(cue: SfxCue, _step: int) -> void: played.append(cue))
	var button := Button.new()
	button.theme_type_variation = &"NoirTab"
	tree.root.add_child(button)
	button.pressed.emit()
	expect_eq(played, [cues.press_cue(&"NoirTab")] as Array[SfxCue], "a button added later is hooked and ticks by its look")
	var card := (load("res://src/ui/components/card_face/card_face.tscn") as PackedScene).instantiate() as BaseButton
	tree.root.add_child(card)
	played.clear()
	card.pressed.emit()
	expect(played.is_empty(), "a card brings its own sound: no tap over it")
	var dialog := (load("res://src/ui/dialogs/modal_dialog/modal_dialog.tscn") as PackedScene).instantiate() as ModalDialog
	dialog.hide()
	tree.root.add_child(dialog)
	dialog.open_dialog("Выйти из-за стола?", "", "Выйти", "Остаться")
	expect_eq(played.count(cues.dialog_open), 1, "an opening dialog slides in")
	dialog.open_dialog("Выйти из-за стола?", "Ещё раз")
	expect_eq(played.count(cues.dialog_open), 1, "an open dialog changing its text stays quiet")
	card.queue_free()
	button.queue_free()
	dialog.queue_free()
	sfx.queue_free()
	await tree.process_frame


func test_series_climbs_and_takes_alternate() -> void:
	var cue := SfxCue.new()
	cue.takes = [AudioStreamWAV.new(), AudioStreamWAV.new(), AudioStreamWAV.new()]
	cue.step_semitones = 1.0
	cue.max_steps = 12
	expect(is_equal_approx(cue.pitch_at(12), 2.0), "twelve semitones double the pitch")
	expect_eq(cue.pitch_at(40), cue.pitch_at(12), "the climb stops at max_steps")
	for last in 3:
		for i in 20:
			expect(cue.take_at(0, last) != last, "a take never plays twice in a row")
	cue.order = SfxCue.Order.BY_STEP
	expect_eq([cue.take_at(0, 2), cue.take_at(1, 0), cue.take_at(9, 0)], [0, 1, 2], "a melody goes by step")


func test_player_keeps_bursts_down() -> void:
	var player := SfxPlayer.new()
	player.voice_count = 2
	tree.root.add_child(player)
	var cue := SfxCue.new()
	cue.takes = [load("res://assets/audio/sfx/cards/land_1.wav")]
	cue.min_gap_sec = 0.5
	expect(player.play(cue), "the first card sounds")
	expect(not player.play(cue), "one right on top of it is dropped")
	expect(not player.play(null) and not player.play(SfxCue.new()), "an empty cue stays quiet")
	player.queue_free()
	await tree.process_frame


## Opens a screen on its demo view; `heard` collects the cues it plays from the very start.
func _open_screen(path: String, heard: Array[SfxCue]) -> Node:
	var node := (load(path) as PackedScene).instantiate()
	node.sfx.ev_played.connect(func(cue: SfxCue, _step: int) -> void: heard.append(cue))
	tree.root.add_child(node)
	node.initialize(node._default_data())
	await tree.process_frame
	return node


func _close_screen(node: Node) -> void:
	node.deinit()
	node.queue_free()
	await tree.process_frame


func test_search_room_and_result_sound() -> void:
	var heard: Array[SfxCue] = []
	var search := await _open_screen("res://src/game/scenes/search/search.tscn", heard)
	_expect_sounds(search.found_cue, "a found opponent")
	await tree.create_timer(1.5).timeout
	expect(heard.count(search.dealt_cue) > 1, "the opening fan deals card by card")
	await _close_screen(search)
	heard.clear()
	var room := await _open_screen("res://src/game/scenes/room/room.tscn", heard)
	expect(heard.is_empty(), "seats shown on entering are no news")
	var view: Dictionary = room.demo_view.data.duplicate(true)
	var last: Variant = (view["seats"] as Array).pop_back()
	# The match context writes the live view first, then tells the screen.
	room.table_view.data = view.duplicate(true)
	room.match_events.ev_view.emit(view, [])
	expect_eq(heard, [room.left_cue] as Array[SfxCue], "a chip is taken when somebody leaves")
	view["seats"].append(last)
	room.table_view.data = view.duplicate(true)
	room.match_events.ev_view.emit(view, [])
	expect(not heard.is_empty() and heard.back() == room.sat_cue, "a chip is laid for a new player")
	room.table_view.data = {}
	await _close_screen(room)
	heard.clear()
	var result := await _open_screen("res://src/game/scenes/result/result.tscn", heard)
	expect(heard.has(result.win_cue) or heard.has(result.lose_cue), "the outcome sounds")
	heard.clear()
	result._play_outcome(1, 15)
	expect_eq(heard, [result.win_cue] as Array[SfxCue], "the first place wins")
	await tree.create_timer(result.payout_delay_sec + 0.2).timeout
	expect(heard.has(result.payout_cue), "won chips pour out after the first note")
	await _close_screen(result)
