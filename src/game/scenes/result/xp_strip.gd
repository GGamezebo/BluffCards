class_name XpStrip
extends Control

## Experience of the finished game in the own card of the result: «+65 XP», the turquoise bar and where the
## level stands now. A tap opens the cloud with the reasons. The numbers are the server's (`ProgressShot`);
## a new level fills the bar to its end, holds it there with the old number, then `badge`, the count and the
## bar turn to the new level at once and the rest is filled.

## The bar starts to move.
signal ev_fill
## The level has changed: everything on the line already belongs to the new one.
signal ev_level_up
## Everything has stood still after a show; `level` = the new level it told of, 0 = none.
signal ev_rested(level: int)

@export_group("Nodes")
@export var body: Control
@export var gain: Label
@export var count: Label
## Crown + «20 / 50» instead of `count`: a full bar that waits for prestige.
@export var need: Control
@export var need_value: Label
@export var bar: XpBar
@export var tap: Button
@export var hint: ResultHint
@export var hide_timer: Timer
@export_group("Feel")
@export var fill_sec: float = 0.75
## The full bar shines, still on the old level.
@export var level_sec: float = 0.4
@export var rest_sec: float = 0.55
## «+65 XP» comes in.
@export var gain_scale: float = 1.35
@export var gain_sec: float = 0.4
## The line opens when the numbers come later than the screen.
@export var unfold_sec: float = 0.3
@export var line_height: float = 60.0

var badge: LevelBadge
var _shot: ProgressShot
## The finished game `_shot` belongs to.
var _game: String = ""
var _tween: Tween
var _opening: Tween
var _pop: Tween
var _ends_at: int = 0


func _ready() -> void:
	hide_timer.timeout.connect(hint.hide)
	tap.pressed.connect(_explain)


## `data` = `result.progress` of `game`; the same numbers again change nothing. `fresh` is asked once, when they
## come: true = play them, `delay` seconds later. `unfold` = the screen has already been seen without them.
func setup(data: Variant, game: String, fresh: Callable, delay: float, unfold: bool) -> void:
	var shot := ProgressShot.of(data)
	if shot == null:
		_clear()
		return
	if _shot != null and game == _game and shot.same_as(_shot):
		return
	_stop()
	hint.hide()
	_game = game
	_shot = shot
	tap.accessibility_name = shot.words()
	badge.show()
	show()
	if not is_inside_tree() or not fresh.call():
		_show(shot.after, shot.xp)
		return
	_show(shot.before, 0)
	_play(maxf(unfold_sec * 2.0 if unfold else 0.01, delay))
	if unfold:
		_opening = create_tween().set_parallel().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
		_opening.tween_property(self, "custom_minimum_size:y", line_height, unfold_sec).from(0.0)
		body.modulate.a = 0.0
		_opening.tween_property(body, "modulate:a", 1.0, unfold_sec).set_delay(unfold_sec)
		_opening.tween_property(badge, "modulate:a", 1.0, unfold_sec).from(0.0)


## Seconds until the bar stands still; 0 = it does.
func time_left() -> float:
	return maxf(0.0, (_ends_at - Time.get_ticks_msec()) / 1000.0)


## A new level is on its way: `ev_rested` will tell of it.
func is_rising() -> bool:
	return _tween != null and _tween.is_valid() and _shot != null and _shot.is_level_up()


func _clear() -> void:
	_stop()
	_game = ""
	_shot = null
	hint.hide()
	hide()
	badge.hide()


## Nothing moves any more and everything a tween was changing is back in its place.
func _stop() -> void:
	for tween: Tween in [_tween, _opening, _pop]:
		if tween != null:
			tween.kill()
	_tween = null
	_opening = null
	_pop = null
	_ends_at = 0
	custom_minimum_size.y = line_height
	body.modulate.a = 1.0
	gain.scale = Vector2.ONE
	bar.rest()
	badge.modulate.a = 1.0
	badge.rest()


func _show(point: Dictionary, got: int) -> void:
	badge.level = int(point["level"])
	bar.share = ProgressShot.share_of(point)
	_say_gain(got)
	_say_level(point)


func _play(delay: float) -> void:
	var from := _shot.before
	var up := _shot.is_level_up()
	# Experience shown by the end of the first run: up to the level's edge, all of it without a new level.
	var first := clampi(int(from["xpNeed"]) - int(from["xp"]), 0, _shot.xp) if up else _shot.xp
	var total := delay + fill_sec + (level_sec + rest_sec if up else 0.0)
	_ends_at = Time.get_ticks_msec() + int(total * 1000.0)
	_tween = create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_tween.tween_interval(delay)
	_tween.tween_callback(_begin)
	_run(from, 1.0 if up else ProgressShot.share_of(_shot.after), 0, first, fill_sec)
	if up:
		var start := _shot.after.duplicate()
		start["xp"] = 0
		_tween.tween_callback(bar.flash)
		_tween.tween_interval(level_sec)
		_tween.tween_callback(_level_up.bind(start))
		_run(start, ProgressShot.share_of(_shot.after), first, _shot.xp, rest_sec)
	_tween.tween_callback(func() -> void: _show(_shot.after, _shot.xp))
	_tween.tween_property(bar, "heat", 0.0, 0.3)
	_tween.tween_callback(func() -> void: ev_rested.emit(int(_shot.after["level"]) if up else 0))


func _begin() -> void:
	bar.heat = 1.0
	gain.pivot_offset = Vector2(0.0, gain.size.y * 0.5)
	_pop = create_tween().set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_pop.tween_property(gain, "scale", Vector2.ONE, gain_sec).from(Vector2.ONE * gain_scale)
	ev_fill.emit()


## `start` = the new level with nothing in it yet (the last one is full at once).
func _level_up(start: Dictionary) -> void:
	bar.share = ProgressShot.share_of(start)
	_say_level(start)
	badge.pop(int(start["level"]))
	ev_level_up.emit()


## One run of the bar inside the level of `point`: to `share`, the gain counting `a` → `b`.
func _run(point: Dictionary, share: float, a: int, b: int, sec: float) -> void:
	var step := func(t: float, from: float) -> void:
		bar.share = lerpf(from, share, t)
		_say_gain(roundi(lerpf(a, b, t)))
		if int(point["xpNeed"]) > 0 and not ProgressShot.waits_for_prestige(point):
			_say_count(roundi(bar.share * int(point["xpNeed"])), int(point["xpNeed"]))
		else:
			_say_level(point)
	_tween.tween_method(step.bind(ProgressShot.share_of(point)), 0.0, 1.0, sec)


func _say_gain(got: int) -> void:
	gain.text = "+%d XP" % got if _shot.xp > 0 else tr("+%d престижа") % _shot.prestige


func _say_level(point: Dictionary) -> void:
	var waits := ProgressShot.waits_for_prestige(point)
	need.visible = waits
	count.visible = not waits
	if waits:
		need_value.text = "%s / %s" % [Cards.chips(int(point["prestige"])), Cards.chips(int(point["prestigeNeed"]))]
	elif int(point["xpNeed"]) <= 0:
		count.text = tr("Максимум")
	else:
		_say_count(int(point["xp"]), int(point["xpNeed"]))


func _say_count(have: int, all: int) -> void:
	need.hide()
	count.show()
	count.text = "%s / %s" % [Cards.chips(have), Cards.chips(all)]


func _explain() -> void:
	hint.text = _shot.words()
	hint.present(gain)
	hide_timer.start()
