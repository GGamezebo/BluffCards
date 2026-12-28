extends SceneTree

const Preview := preload("music_preview.gd")

## Headless transport check. Silent PCM exists only in this test.
func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var preview := preload("music_preview.tscn").instantiate() as Preview
	var silence := AudioStreamWAV.new()
	silence.mix_rate = 8000
	silence.format = AudioStreamWAV.FORMAT_8_BITS
	var samples := PackedByteArray()
	samples.resize(120 * silence.mix_rate)
	silence.data = samples
	preview.bed = silence
	preview.pulse = silence
	preview.guitar = silence
	preview.bass = silence
	preview.fade_seconds = 0.1
	root.add_child(preview)
	var rows := preview.get_node("Panel/Rows")
	var played: Array[SfxCue] = []
	preview.sfx.ev_played.connect(func(cue: SfxCue, _step: int) -> void: played.append(cue))
	await create_timer(0.3).timeout
	var start := preview.music.get_playback_position()
	var ok := start > 0 and preview._gain.is_equal_approx(Vector4.ONE)
	for button in ["Low", "Watch", "Table", "Low"]:
		rows.get_node(button).pressed.emit()
		await create_timer(0.03).timeout
		ok = ok and preview.music.get_playback_position() >= start
	await create_timer(0.2).timeout
	ok = ok and preview._gain.is_equal_approx(preview.low_mix)
	preview.get_node("Reveal").wait_time = 0.4
	rows.get_node("Reveal").pressed.emit()
	rows.get_node("Table").pressed.emit()
	await create_timer(0.2).timeout
	ok = ok and preview._gain.is_equal_approx(preview.watch_mix)
	for button in ["Click", "Shuffle", "Turn", "Four", "Error"]:
		rows.get_node(button).pressed.emit()
	await create_timer(0.45).timeout
	ok = ok and preview._gain.is_equal_approx(Vector4.ONE) and played.size() == 6
	for i in preview.switches.size():
		var toggle := preview.switches[i]
		toggle.button_pressed = false
		toggle.pressed.emit()
		await create_timer(0.18).timeout
		var expected := Vector4.ONE
		expected[i] = 0.0
		ok = ok and preview._gain.is_equal_approx(expected)
		toggle.button_pressed = true
		toggle.pressed.emit()
		await create_timer(0.18).timeout
		ok = ok and preview._gain.is_equal_approx(Vector4.ONE)
	ok = ok and preview.music.get_playback_position() > start + 0.8
	print("music_preview ok=", ok, " start=", start, " end=", preview.music.get_playback_position(),
		" cues=", played.size(), " size=", rows.size)
	preview.queue_free()
	await create_timer(0.35).timeout
	quit(0 if ok else 1)
