extends TestCase

## UI sounds: a press sounds by the button's look, dialogs rustle in and out, hand cards flick.

const CUES := "res://src/features/sfx/ui_sfx_cues.tres"


func _stream(file: String) -> AudioStream:
	return load("res://assets/audio/sfx/%s.wav" % file) as AudioStream


func _voice_streams(sfx: UiSfx) -> Array:
	var streams := []
	for voice: AudioStreamPlayer in sfx.get("_voices"):
		streams.append(voice.stream)
	return streams


func test_press_cue_follows_the_look() -> void:
	var cues := load(CUES) as UiSfxCues
	expect_eq(cues.press_cue(&"NoirGoldButton").stream, _stream("chip"), "the main action clacks a chip")
	expect_eq(cues.press_cue(&"NoirTab").stream, _stream("tick"), "tabs tick")
	expect_eq(cues.press_cue(&"NoirLineButton"), cues.press_default, "a look without an entry taps")
	expect_eq(cues.press_cue(&""), cues.press_default, "a button without a look taps")
	var theme := Theme.new()
	theme.set_type_variation(&"NoirGoldWide", &"NoirGoldButton")
	expect_eq(cues.press_cue(&"NoirGoldWide", theme).stream, _stream("chip"), "a derived look sounds like its base")
	for look: StringName in cues.press_by_look:
		expect(ThemeDB.get_project_theme().is_type_variation(look, &"Button"), "cue look %s exists in the theme" % look)


func test_buttons_and_dialogs_play_through_the_app_sound() -> void:
	var sfx := (load("res://src/features/sfx/ui_sfx.tscn") as PackedScene).instantiate() as UiSfx
	tree.root.add_child(sfx)
	var button := Button.new()
	button.theme_type_variation = &"NoirTab"
	tree.root.add_child(button)
	button.pressed.emit()
	expect(_voice_streams(sfx).has(_stream("tick")), "a button added later is hooked and ticks by its look")
	var dialog := (load("res://src/ui/dialogs/modal_dialog/modal_dialog.tscn") as PackedScene).instantiate() as ModalDialog
	dialog.hide()
	tree.root.add_child(dialog)
	dialog.open_dialog("Выйти из-за стола?", "", "Выйти", "Остаться")
	expect(_voice_streams(sfx).has(_stream("sheet")), "an opening dialog rustles")
	var opened := _voice_streams(sfx).count(_stream("sheet"))
	dialog.open_dialog("Выйти из-за стола?", "Ещё раз")
	expect_eq(_voice_streams(sfx).count(_stream("sheet")), opened, "an open dialog changing its text stays quiet")
	button.queue_free()
	dialog.queue_free()
	sfx.queue_free()
	await tree.process_frame


func test_hand_card_flicks_up_and_down() -> void:
	var viewport := SubViewport.new()
	viewport.size = Vector2i(720, 1560)
	tree.root.add_child(viewport)
	var scene: Node = load("res://src/game/scenes/table/table.tscn").instantiate()
	viewport.add_child(scene)
	scene.initialize(scene._default_data())
	for i in 8:
		await tree.process_frame
	var hand := scene.hand as HandView
	var card := hand.fan.get_child(0) as CardFace
	var point := card.corner_suit.global_position + card.corner_suit.size * 0.5
	for lifted in [true, false]:
		hand.card_sound.pitch_scale = 9.0
		for pressed in [true, false]:
			var event := InputEventMouseButton.new()
			event.button_index = MOUSE_BUTTON_LEFT
			event.pressed = pressed
			event.position = point
			viewport.push_input(event, true)
		var pitch := hand.lift_pitch if lifted else hand.drop_pitch
		expect(absf(hand.card_sound.pitch_scale - pitch) <= pitch * hand.flick_jitter + 0.001,
			"a %s card flicks at its pitch" % ("lifted" if lifted else "lowered"))
	scene.deinit()
	viewport.queue_free()
	await tree.process_frame
