class_name AwardFx
extends Control

## The player's own bonus for a good move, told to nobody else: its sign with «+N» flashes over the felt
## above the hand, two chips fly to the own plate. About a second, takes no input, holds no move.
## The table says where (`play`); a newer bonus replaces the one on screen.

signal ev_shown
## A chip touched the plate; the last one settles the sum.
signal ev_chip_landed(index: int, last: bool)
## The flash is gone.
signal ev_done

@export var looks: AwardSet
@export_group("Nodes")
@export var burst: Control
@export var icon: TextureRect
@export var amount: Label
@export var glow: TextureRect
@export var sparks: Array[TextureRect] = []
@export var chips: Array[TextureRect] = []
@export_group("Feel")
## Height the burst is drawn at; a lower place scales it down.
@export var design_height: float = 120.0
@export_range(0.1, 1.0) var min_scale: float = 0.5
@export var pop_sec: float = 0.2
@export var hold_sec: float = 0.55
@export var fade_sec: float = 0.24
## The first chip lifts off this long after the start, the next one `chip_gap_sec` later.
@export var chip_at_sec: float = 0.38
@export var chip_gap_sec: float = 0.09
@export var chip_fly_sec: float = 0.44
## Where the chips lift off, px sideways from the middle of the burst: beside the sign, not over it.
@export var chips_from: float = -190.0
## The flight bends this far to the side, in shares of its length.
@export var arc: float = 0.3

var _tweens: Array[Tween] = []


func _ready() -> void:
	visible = false


func is_playing() -> bool:
	return visible


## The flash never gets lower than this.
func least_height() -> float:
	return design_height * min_scale


## `items` = the server's {id, coins}, the most important first; `center` and `room` = middle and free
## height of the place, `target` = where the chips go (global).
func play(items: Array[Dictionary], center: Vector2, room: float, target: Vector2) -> void:
	stop()
	if items.is_empty():
		return
	icon.texture = looks.of(str(items[0].get("id", ""))).icon
	amount.text = "+%d" % AwardSet.total(items)
	visible = true
	var k := clampf(room / design_height, min_scale, 1.0)
	burst.pivot_offset = burst.size * 0.5
	burst.global_position = center - burst.size * 0.5
	var pop := _tween()
	burst.modulate.a = 0.0
	burst.scale = Vector2.ONE * k * 0.6
	pop.set_parallel().tween_property(burst, "modulate:a", 1.0, pop_sec * 0.6)
	pop.tween_property(burst, "scale", Vector2.ONE * k, pop_sec).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	pop.chain().tween_interval(hold_sec)
	pop.chain().tween_property(burst, "modulate:a", 0.0, fade_sec)
	pop.tween_property(burst, "scale", Vector2.ONE * k * 0.94, fade_sec)
	var shine := _tween().set_trans(Tween.TRANS_SINE)
	glow.modulate.a = 0.0
	shine.tween_property(glow, "modulate:a", 1.0, pop_sec)
	shine.tween_property(glow, "modulate:a", 0.35, hold_sec)
	for i in sparks.size():
		var spark := sparks[i]
		spark.scale = Vector2.ZERO
		var twinkle := _tween().set_trans(Tween.TRANS_SINE)
		twinkle.tween_interval(pop_sec * 0.6 + i * 0.1)
		twinkle.tween_property(spark, "scale", Vector2.ONE, 0.14)
		twinkle.tween_property(spark, "scale", Vector2.ZERO, 0.26)
	for i in chips.size():
		_fly(i, center + Vector2(chips_from * k, 0.0), target, k)
	ev_shown.emit()


func stop() -> void:
	for tween in _tweens:
		tween.kill()
	_tweens.clear()
	visible = false


func _fly(index: int, from: Vector2, to: Vector2, k: float) -> void:
	var chip := chips[index]
	chip.visible = false
	var way := to - from
	var bend := from + way * 0.45 + way.orthogonal() * -arc * (1.0 + 0.25 * index)
	var tween := _tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	tween.tween_interval(chip_at_sec + index * chip_gap_sec)
	tween.tween_callback(chip.show)
	tween.tween_method(func(t: float) -> void:
		chip.global_position = from.lerp(bend, t).lerp(bend.lerp(to, t), t) - chip.size * 0.5
		chip.rotation = t * TAU * 0.75
		chip.scale = Vector2(cos(t * TAU) * 0.35 + 0.65, 1.0) * lerpf(k, 0.7, t), 0.0, 1.0, chip_fly_sec)
	tween.tween_callback(func() -> void:
		chip.hide()
		var last := index == chips.size() - 1
		if last:
			_finish_when_faded()
		ev_chip_landed.emit(index, last))


func _finish_when_faded() -> void:
	var tween := _tween()
	tween.tween_interval(maxf(0.01, pop_sec + hold_sec + fade_sec - chip_at_sec - chips.size() * chip_gap_sec - chip_fly_sec + 0.1))
	tween.tween_callback(func() -> void:
		visible = false
		ev_done.emit())


func _tween() -> Tween:
	var tween := create_tween()
	_tweens.append(tween)
	return tween
