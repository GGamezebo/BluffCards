class_name SfxPlayer
extends Node

## Plays `SfxCue`s on a small pool of voices. `UiSfx` (buttons, dialogs) and a screen's own sounds
## (`TableSfx`) build on it; a screen with one or two sounds may use it as it is.

signal ev_played(cue: SfxCue, step: int)

## Bus of every sound of this player (`default_bus_layout.tres`); a missing bus falls back to Master.
@export var bus: StringName = &"SFX"
## Sounds that may ring at once; when all ring, the oldest one is cut.
@export_range(1, 32) var voice_count: int = 6

var _voices: Array[AudioStreamPlayer] = []
## Order of starts per voice, so the oldest one gives way.
var _started: Array[int] = []
var _starts: int = 0
## Per cue: the take played last and when (cues are shared resources and keep no state).
var _last_take: Dictionary[SfxCue, int] = {}
var _last_msec: Dictionary[SfxCue, int] = {}


func _ready() -> void:
	var target := bus if AudioServer.get_bus_index(bus) >= 0 else &"Master"
	for i in maxi(1, voice_count):
		var voice := AudioStreamPlayer.new()
		voice.bus = target
		add_child(voice)
		_voices.append(voice)
		_started.append(0)


## Plays `cue`; `step` = its place in a series (0 = first or no series). False when nothing sounded:
## no recording, or the cue played less than its `min_gap_sec` ago.
func play(cue: SfxCue, step: int = 0) -> bool:
	if cue == null or cue.takes.is_empty() or _voices.is_empty():
		return false
	var now := Time.get_ticks_msec()
	if _last_msec.has(cue) and now - _last_msec[cue] < cue.min_gap_sec * 1000.0:
		return false
	var take := cue.take_at(step, _last_take.get(cue, -1))
	if cue.takes[take] == null:
		return false
	_last_msec[cue] = now
	_last_take[cue] = take
	var index := _free_voice()
	_starts += 1
	_started[index] = _starts
	var voice := _voices[index]
	voice.stream = cue.takes[take]
	voice.volume_db = cue.volume_db + randf_range(-cue.volume_jitter_db, cue.volume_jitter_db)
	voice.pitch_scale = cue.pitch_at(step) * (1.0 + randf_range(-cue.pitch_jitter, cue.pitch_jitter))
	voice.play()
	ev_played.emit(cue, step)
	return true


func _free_voice() -> int:
	var oldest := 0
	for i in _voices.size():
		if not _voices[i].playing:
			return i
		if _started[i] < _started[oldest]:
			oldest = i
	return oldest
