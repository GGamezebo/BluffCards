extends SceneTree

const NightTable := preload("res://src/game/scenes/app_root/night_table.gd")

## Offline render of the guitar rotation. Keep memory independent of listening time.
func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var player := preload("res://src/game/scenes/app_root/night_table.tscn").instantiate() as NightTable
	root.add_child(player)
	player.stop()
	player.set_process(false)
	var playback := player.stream.instantiate_playback()
	var rate := int(AudioServer.get_mix_rate())
	var period := int(player.layers[0].get_length())
	var ok := true
	var peak := 0.0
	playback.start()
	for cycle in player.phrases.size():
		for second in period:
			if second % 30 == 12:
				player._apply(player.low_mix)
				player._apply_piano(0.0)
				player._apply_response(player.response_level)
			elif second == 0 or second == int(player.split_seconds) or second % 30 == 21:
				var bit := 1 if second < player.split_seconds else 2
				var guitar := float((player.phrases[cycle] & bit) != 0)
				player._apply(Vector4(1, 1, guitar, 1))
				player._apply_response(0.0)
				player._apply_piano(0.72 if guitar > 0 else 1.12)
			var remaining := rate
			var energy := 0.0
			while remaining > 0:
				var block := mini(512, remaining)
				var frames := playback.mix_audio(1.0, block)
				if frames.size() != block:
					push_error("Short audio block")
					quit(1)
					return
				for i in range(0, block, 16):
					energy += frames[i].length_squared()
					peak = maxf(peak, maxf(absf(frames[i].x), absf(frames[i].y)))
				remaining -= block
			if energy < 0.0001 or not is_finite(energy):
				push_error("Unexpected silence or invalid samples at %d" % (cycle * period + second))
				ok = false
		var pos := playback.get_playback_position()
		print("pass=", cycle + 1, " position=", pos, " peak=", peak)
		ok = ok and minf(pos, absf(period - pos)) < 0.1
	playback.stop()
	player.queue_free()
	await create_timer(0.25).timeout
	quit(0 if ok and peak < 1.0 else 1)
