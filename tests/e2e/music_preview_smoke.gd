extends SceneTree

const Preview := preload("music_preview.gd")

## Headless transport check. Uses the production renders and controller.
func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var preview := preload("music_preview.tscn").instantiate() as Preview
	preview.get_node("Music").fade_seconds = 0.1
	root.add_child(preview)
	var rows := preview.get_node("Panel/Rows")
	var played: Array[SfxCue] = []
	preview.sfx.ev_played.connect(func(cue: SfxCue, _step: int) -> void: played.append(cue))
	await create_timer(0.3).timeout
	var start := preview.music.get_playback_position()
	var ok := start > 0 and preview.music.gain.is_equal_approx(Vector4.ONE)
	ok = ok and is_equal_approx(preview.music.volume_db, -1.5)
	ok = ok and preview.music.layers.size() == 6 and preview.music.piano_gain > 0 and is_zero_approx(preview.music.response_gain)
	preview.music.events.ev_music_table.emit(2, false)
	await create_timer(0.2).timeout
	ok = ok and preview.music.response_gain > 0
	rows.get_node("Watch").pressed.emit()
	await create_timer(0.2).timeout
	ok = ok and preview.music.gain.is_equal_approx(preview.music.watch_mix) and preview.music.piano_gain > 1.0
	ok = ok and is_zero_approx(preview.music.response_gain)
	for button in ["Low", "Watch", "Table", "Low"]:
		rows.get_node(button).pressed.emit()
		await create_timer(0.03).timeout
		ok = ok and preview.music.get_playback_position() >= start
	await create_timer(0.2).timeout
	ok = ok and preview.music.gain.is_equal_approx(preview.music.low_mix) and is_zero_approx(preview.music.piano_gain)
	ok = ok and is_equal_approx(preview.music.response_gain, 1.0)
	rows.get_node("Response").button_pressed = false
	await create_timer(0.18).timeout
	ok = ok and is_zero_approx(preview.music.response_gain)
	rows.get_node("Response").button_pressed = true
	await create_timer(0.18).timeout
	ok = ok and is_equal_approx(preview.music.response_gain, 1.0)
	preview.music.reveal_timer.wait_time = 0.4
	rows.get_node("Reveal").pressed.emit()
	rows.get_node("Table").pressed.emit()
	await create_timer(0.2).timeout
	ok = ok and preview.music.gain.is_equal_approx(preview.music.reveal_mix)
	ok = ok and is_zero_approx(preview.music.response_gain)
	for button in ["Click", "Shuffle", "Turn", "Four", "Error"]:
		rows.get_node(button).pressed.emit()
	await create_timer(0.45).timeout
	ok = ok and preview.music.gain.is_equal_approx(Vector4.ONE) and played.size() == 6
	for i in preview.switches.size():
		var toggle := preview.switches[i]
		toggle.button_pressed = false
		toggle.pressed.emit()
		await create_timer(0.18).timeout
		var expected := Vector4.ONE
		expected[i] = 0.0
		ok = ok and preview.music.gain.is_equal_approx(expected)
		toggle.button_pressed = true
		toggle.pressed.emit()
		await create_timer(0.18).timeout
		ok = ok and preview.music.gain.is_equal_approx(Vector4.ONE)
	ok = ok and preview.music.get_playback_position() > start + 0.8
	var length := preview.music.layers[0].get_length()
	for layer in preview.music.layers:
		ok = ok and is_equal_approx(layer.get_length(), length) and layer.has_loop()
	# Let the transport cross the seam itself. The second pass rests both guitar phrases.
	preview.music.seek(length - 0.6)
	await create_timer(1.1).timeout
	ok = ok and preview.music.playing and preview.music.get_playback_position() < 1.0
	ok = ok and preview.music.gain.is_equal_approx(Vector4(1, 1, 0, 1))
	preview.music.seek(preview.music.split_seconds + 1.0)
	await create_timer(0.35).timeout
	ok = ok and preview.music.gain.is_equal_approx(Vector4(1, 1, 0, 1))
	print("music_preview ok=", ok, " start=", start, " end=", preview.music.get_playback_position(),
		" cues=", played.size(), " size=", rows.size)
	preview.queue_free()
	await create_timer(0.35).timeout
	quit(0 if ok else 1)
