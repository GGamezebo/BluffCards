extends CenterContainer

enum Mode { TABLE, LOW, WATCH }

## Aligned, equal-length renders with the same loop boundaries.
@export var bed: AudioStream
@export var pulse: AudioStream
@export var guitar: AudioStream
## Seconds to reach the next balance from the current one.
@export_range(0.1, 8.0) var fade_seconds := 2.4
## Linear gains for bed, pulse and guitar.
@export var low_mix := Vector3(1, 0.35, 0)
@export var watch_mix := Vector3(0.88, 0, 0)

@onready var music: AudioStreamPlayer = $Music
@onready var sfx: TableSfx = $TableSfx
@onready var status: Label = $Panel/Rows/Status
@onready var modes: Array[Button] = [$Panel/Rows/Table, $Panel/Rows/Low, $Panel/Rows/Watch]

var _mix := AudioStreamSynchronized.new()
var _gain := Vector3.ZERO
var _fade: Tween
var _mode := Mode.TABLE


func _ready() -> void:
	for i in modes.size():
		modes[i].pressed.connect(_select.bind(i))
	_select(Mode.TABLE)
	if bed == null:
		status.text = "Нет Night Table • доступны звуки стола"
		return
	_mix.stream_count = 3
	var layers: Array[AudioStream] = [bed, pulse, guitar]
	for i in layers.size():
		if layers[i] == null:
			continue
		if not is_equal_approx(layers[i].get_length(), bed.get_length()):
			status.text = "Проверьте длительность слоёв"
			return
		_mix.set_sync_stream(i, layers[i])
	music.stream = _mix
	_apply(Vector3.ZERO)
	music.play()
	_transition()


func _select(mode: Mode) -> void:
	_mode = mode
	for i in modes.size():
		modes[i].theme_type_variation = &"NoirGoldButton" if i == mode else &"NoirGhostButton"
	_transition()


func _transition() -> void:
	if not music.playing:
		return
	var target := Vector3.ONE
	if _mode == Mode.LOW:
		target = low_mix
	if _mode == Mode.WATCH or not $Reveal.is_stopped():
		target = watch_mix
	if _fade:
		_fade.kill()
	_fade = create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_fade.tween_method(_apply, _gain, target, fade_seconds)


func _apply(value: Vector3) -> void:
	_gain = value
	for i in _mix.stream_count:
		_mix.set_sync_stream_volume(i, maxf(-80.0, linear_to_db(value[i])))


func _process(_delta: float) -> void:
	if music.stream == null:
		return
	var seconds := int(music.get_playback_position())
	status.text = "%02d:%02d  •  %s" % [floori(seconds / 60.0), seconds % 60,
		"Вскрытие" if not $Reveal.is_stopped() else modes[_mode].text]


func _reveal() -> void:
	sfx.play(sfx.cues.card_flipped)
	$Reveal.start()
	_transition()


func _cue(key: String) -> void:
	sfx.play(sfx.cues.get(key) as SfxCue)
