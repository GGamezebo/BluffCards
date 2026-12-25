class_name TimeLapse
extends CanvasLayer

## Fast forward of an evening: the scene tree itself runs faster (`Engine.time_scale`), so whatever
## goes on underneath really rushes by, under speed lines, cinema bars and a big clock whose hands
## spin from the evening to midnight. The owner keeps the game going while `feeding()`, then calls
## `arrive()`: the clock strikes twelve, a flash hides the cut (`ev_cut`), and the picture opens
## again (`ev_done`).

## Another half an hour has gone by; `step` counts them.
signal ev_tick(step: int)
## Twelve.
signal ev_arrived
## The screen is fully covered: change the scene now.
signal ev_cut
## Everything is off the screen.
signal ev_done

enum State { IDLE, RACE, ARRIVAL }

@export_group("Nodes")
@export var root: Control
@export var dim: ColorRect
@export var lines: ColorRect
@export var top_bar: Control
@export var bottom_bar: Control
@export var speed_row: CanvasItem
@export var speed_label: Label
@export var arrows: CanvasItem
@export var clock: Control
@export var hour_hand: Control
@export var minute_hand: Control
@export var hour_sweep: CanvasItem
@export var minute_sweep: CanvasItem
@export var digits: Label
@export var caption: Control
@export var flash: ColorRect
@export_group("Story time")
## Clock time at the start and at the end, minutes from midnight.
@export var from_min: int = 19 * 60
@export var to_min: int = 24 * 60
@export var tick_every_min: int = 30
@export_group("Pace")
## Real seconds of the race.
@export var race_sec: float = 5.2
## The owner starts new moves during this share of it.
@export_range(0.0, 1.0) var feed_share: float = 0.8
## The clock waits at this share of its way for the last move to end.
@export_range(0.0, 1.0) var race_way: float = 0.96
## How much faster the game runs at the slow ends of the race…
@export var slow_speed: float = 2.5
## …and in its middle.
@export var top_speed: float = 11.0
## The bars, the dimming and the clock come in.
@export var enter_sec: float = 0.45
## The last minutes to twelve.
@export var strike_sec: float = 0.55
## The flash grows this long and fades three times longer.
@export var flash_sec: float = 0.16
## The new scene lays itself out unseen under the full flash.
@export var settle_sec: float = 0.08
## The new scene stands under the clock this long.
@export var midnight_sec: float = 1.0
## Everything leaves the screen.
@export var leave_sec: float = 0.45
@export_group("Look")
## Length of a hand's light trail at the top of the race, radians.
@export var trail_rad: float = 3.4
## The hour hand's trail as a share of the minute hand's.
@export var hour_trail_share: float = 0.35
## Speed of the lines at the slow ends and at the top of the race.
@export var lines_slow_speed: float = 0.4
@export var lines_speed: float = 2.6
## How bright the lines are at the top of the race.
@export_range(0.0, 1.0) var lines_strength: float = 0.55
## The arrows breathe this fast, radians a second.
@export var arrows_pulse: float = 9.0
## The clock swells to this size on the stroke of twelve.
@export var strike_scale: float = 1.08

var _state: State = State.IDLE
var _time: float = 0.0
var _way: float = 0.0
var _ticks: int = 0
var _travel: float = 0.0
var _tween: Tween
## `Engine.time_scale` of the running frame, to get real seconds out of `delta`.
var _scale: float = 1.0


func _ready() -> void:
	root.resized.connect(_fit_lines)
	_fit_lines()
	hide()


func _exit_tree() -> void:
	_set_speed(1.0)


func running() -> bool:
	return _state != State.IDLE


## The race is on: go on playing.
func feeding() -> bool:
	return _state == State.RACE and _time < race_sec * feed_share


func play() -> void:
	_stop()
	_state = State.RACE
	_time = 0.0
	_ticks = 0
	_travel = 0.0
	caption.modulate.a = 0.0
	flash.modulate.a = 0.0
	clock.scale = Vector2.ONE
	speed_row.modulate.a = 1.0
	_set_way(0.0)
	_set_presence(0.0)
	show()


## The clock runs out its last minutes and the cut comes.
func arrive() -> void:
	if _state != State.RACE:
		return
	_state = State.ARRIVAL
	_set_speed(1.0)
	_set_presence(1.0)
	_stop()
	_tween = create_tween()
	_tween.tween_method(_set_way, _way, 1.0, strike_sec).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_tween.parallel().tween_method(_set_rush, _rush(), 0.0, strike_sec)
	_tween.parallel().tween_property(speed_row, "modulate:a", 0.0, strike_sec * 0.5)
	_tween.tween_callback(ev_arrived.emit)
	_tween.tween_property(flash, "modulate:a", 1.0, flash_sec).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	_tween.parallel().tween_property(clock, "scale", Vector2.ONE * strike_scale, flash_sec)
	_tween.tween_callback(_cut)
	_tween.tween_interval(settle_sec)
	_tween.tween_property(flash, "modulate:a", 0.0, flash_sec * 3.0).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	_tween.parallel().tween_property(clock, "scale", Vector2.ONE, flash_sec * 3.0).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_tween.tween_interval(midnight_sec)
	_tween.tween_method(_set_presence, 1.0, 0.0, leave_sec).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_tween.tween_callback(_finish)


## Off the screen at once, normal speed again; none of the signals comes any more.
func abort() -> void:
	_stop()
	_set_speed(1.0)
	_state = State.IDLE
	hide()


func _cut() -> void:
	caption.modulate.a = 1.0
	ev_cut.emit()


func _finish() -> void:
	_state = State.IDLE
	hide()
	ev_done.emit()


func _process(delta: float) -> void:
	if _state != State.RACE:
		return
	_time += delta / _scale
	_set_presence(minf(1.0, _time / enter_sec))
	var x := clampf(_time / race_sec, 0.0, 1.0)
	_set_way(race_way * smoothstep(0.0, 1.0, x))
	_set_rush(_rush())
	_travel += delta / _scale * lerpf(lines_slow_speed, lines_speed, _rush())
	(lines.material as ShaderMaterial).set_shader_parameter("travel", _travel)
	arrows.modulate.a = 0.55 + 0.45 * sin(_time * arrows_pulse)
	_set_speed(lerpf(slow_speed, top_speed, _rush()))


## How fast the evening flies right now: 0 at both ends of the race, 1 in its middle.
func _rush() -> float:
	var x := clampf(_time / race_sec, 0.0, 1.0)
	return 4.0 * x * (1.0 - x)


func _set_speed(value: float) -> void:
	_scale = value
	Engine.time_scale = value


## The hands and the digits at `way` (0…1, a little over 1 while the clock strikes) of the evening.
func _set_way(way: float) -> void:
	_way = way
	var now := lerpf(from_min, to_min, way)
	var minute := now / 60.0 * TAU
	hour_hand.rotation = now / 720.0 * TAU
	minute_hand.rotation = minute
	(hour_sweep.material as ShaderMaterial).set_shader_parameter("angle", hour_hand.rotation)
	(minute_sweep.material as ShaderMaterial).set_shader_parameter("angle", minute)
	var shown := mini(roundi(now), to_min)
	@warning_ignore("integer_division")
	digits.text = "%02d:%02d" % [shown / 60 % 24, shown % 60]
	@warning_ignore("integer_division")
	var ticks := (shown - from_min) / tick_every_min
	if ticks > _ticks:
		_ticks = ticks
		ev_tick.emit(ticks)


func _set_rush(rush: float) -> void:
	(minute_sweep.material as ShaderMaterial).set_shader_parameter("span", trail_rad * rush)
	(hour_sweep.material as ShaderMaterial).set_shader_parameter("span", trail_rad * hour_trail_share * rush)
	(lines.material as ShaderMaterial).set_shader_parameter("strength", lines_strength * rush)
	if _state == State.RACE:
		speed_label.text = "×%d" % roundi(_scale)


## 0 = not there, 1 = the bars are in, the dimming and the clock stand.
func _set_presence(share: float) -> void:
	dim.modulate.a = share
	lines.modulate.a = share
	clock.modulate.a = share
	caption.modulate.a = minf(caption.modulate.a, share)
	top_bar.position.y = -top_bar.size.y * (1.0 - share)
	bottom_bar.position.y = root.size.y - bottom_bar.size.y * share


func _fit_lines() -> void:
	(lines.material as ShaderMaterial).set_shader_parameter("rect_size", root.size)


func _stop() -> void:
	if _tween != null and _tween.is_valid():
		_tween.kill()
	_tween = null
