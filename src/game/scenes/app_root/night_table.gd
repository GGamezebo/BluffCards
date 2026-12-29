extends AudioStreamPlayer

## All six renders run on the same sample clock, even when inaudible.
enum Mode { TABLE, LOW, WATCH }

@export var events: RootEvents
@export var layers: Array[AudioStream]
## Number of local cards at which the extra bass responses enter.
@export_range(1, 6) var low_cards := 2
## Duration of a full change in balance.
@export_range(0.1, 8.0) var fade_seconds := 1.35
## Gains in render order: keys, brushes, guitar, bass.
@export var low_mix := Vector4(0.74, 0, 0, 0.69)
## Keep a little bass under the keys when watching.
@export var watch_mix := Vector4(1.48, 0, 0, 0.12)
## Brief breath before the card turns.
@export var reveal_mix := Vector4(0.45, 0, 0, 0.04)
## Time to clear space for the flip and verdict.
@export_range(0.1, 1.0) var reveal_fade := 0.28
## Extra bass responses, only near the end of the local hand.
@export_range(0.0, 1.0) var response_level := 1.0
## Alternate guitar entries on successive passes. Each bit enables one phrase.
@export var phrases := PackedInt32Array([3, 0, 2, 1, 0, 3, 1, 2, 0])
## Change the guitar gate in the silence between the two phrases.
@export var split_seconds := 66.0

var mode := Mode.TABLE
var gain := Vector4.ZERO
var enabled := Vector4.ONE
var piano_gain := 0.0
var response_gain := 0.0
var response_enabled := true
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
	_apply_response(0.0)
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
		_second = pos >= split_seconds
		if mode != Mode.TABLE or not reveal_timer.is_stopped():
			return
		transition()


func transition() -> void:
	var target := Vector4.ONE
	if mode == Mode.LOW:
		target = low_mix
	if mode == Mode.WATCH:
		target = watch_mix
	var revealing := not reveal_timer.is_stopped()
	if revealing:
		target = reveal_mix
	var response := response_level if mode == Mode.LOW and response_enabled and not revealing else 0.0
	var duration := minf(fade_seconds, reveal_fade) if revealing else fade_seconds
	if not phrases.is_empty():
		var mask := phrases[_pass % phrases.size()]
		if (mask & (2 if _second else 1)) == 0:
			target.z = 0
	# Let the electric piano take the foreground while the guitar rests.
	var piano := 0.72 if target.z > 0 else 1.12
	if mode == Mode.WATCH:
		piano = 1.28
	if revealing or mode == Mode.LOW:
		piano = 0.0
	if _fade:
		_fade.kill()
	_fade = create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_fade.tween_method(_apply, gain, target * enabled, duration)
	_fade.parallel().tween_method(_apply_response, response_gain, response, duration)
	_fade.parallel().tween_method(_apply_piano, piano_gain, piano * enabled.x, duration)


func _apply_piano(value: float) -> void:
	piano_gain = value
	_mix.set_sync_stream_volume(5, maxf(-80.0, linear_to_db(value)))


func _apply(value: Vector4) -> void:
	gain = value
	for i in 4:
		_mix.set_sync_stream_volume(i, maxf(-80.0, linear_to_db(value[i])))


func _apply_response(value: float) -> void:
	response_gain = value
	_mix.set_sync_stream_volume(4, maxf(-80.0, linear_to_db(value * 1.65)))
