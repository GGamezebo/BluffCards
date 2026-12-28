extends AudioStreamPlayer

## All four renders run on the same sample clock, even when inaudible.
enum Mode { TABLE, LOW, WATCH }

@export var events: RootEvents
@export var layers: Array[AudioStream]
## Number of local cards at which the arrangement becomes sparse.
@export_range(1, 6) var low_cards := 2
## Duration of a full change in balance.
@export_range(0.1, 8.0) var fade_seconds := 2.4
## Gains in render order: mid band, high band, guitar, low band.
@export var low_mix := Vector4(1, 0.35, 0, 0.9)
@export var watch_mix := Vector4(0.84, 0.16, 0, 0.62)
## Alternate guitar entries on successive passes. Each bit enables one phrase.
@export var phrases := PackedInt32Array([3, 0, 2, 1, 0, 3, 1, 2, 0])
## Change the guitar gate in the silence between the two phrases.
@export var split_seconds := 66.0

var mode := Mode.TABLE
var gain := Vector4.ZERO
var enabled := Vector4.ONE
var _listener := EventListener.new()
var _mix := AudioStreamSynchronized.new()
var _fade: Tween
var _previous := 0.0
var _pass := 0
var _second := false
@onready var reveal_timer: Timer = $Reveal


func _ready() -> void:
	_mix.stream_count = layers.size()
	for i in layers.size():
		_mix.set_sync_stream(i, layers[i])
	stream = _mix
	_listener.add(reveal_timer.timeout, transition)
	if events:
		_listener.add(events.ev_music_table, table)
		_listener.add(events.ev_music_reveal, reveal)
		_listener.add(events.ev_music_leave, leave)
	_apply(Vector4.ZERO)
	play()
	transition()


func _exit_tree() -> void:
	_listener.deinit()


func table(cards: int, watching: bool) -> void:
	var next := Mode.TABLE
	if watching:
		next = Mode.WATCH
	elif cards >= 0 and cards <= low_cards:
		next = Mode.LOW
	if next != mode:
		mode = next
		transition()


func leave() -> void:
	reveal_timer.stop()
	mode = Mode.TABLE
	transition()


func reveal() -> void:
	reveal_timer.start()
	transition()


func _process(_delta: float) -> void:
	var pos := fposmod(get_playback_position(), layers[0].get_length())
	if _previous - pos > layers[0].get_length() / 2.0:
		_pass += 1
	_previous = pos
	if _second != (pos >= split_seconds):
		_second = not _second
		transition()


func transition() -> void:
	var target := Vector4.ONE
	if mode == Mode.LOW:
		target = low_mix
	if mode == Mode.WATCH or not reveal_timer.is_stopped():
		target = watch_mix
	if not phrases.is_empty():
		var mask := phrases[_pass % phrases.size()]
		if (mask & (2 if _second else 1)) == 0:
			target.z = 0
	if _fade:
		_fade.kill()
	_fade = create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_fade.tween_method(_apply, gain, target * enabled, fade_seconds)


func _apply(value: Vector4) -> void:
	gain = value
	for i in layers.size():
		_mix.set_sync_stream_volume(i, maxf(-80.0, linear_to_db(value[i])))
