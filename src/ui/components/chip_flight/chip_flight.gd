extends RefCounted

## Shared by the chest, the club gift and live results. The owner cancels its tween on close.
const CONTACT := 0.85


static func add(tween: Tween, chip: Control, start: Vector2, target: Vector2, bend: Vector2, delay: float, duration: float) -> void:
	chip.hide()
	chip.pivot_offset = chip.size * 0.5
	var over := start.lerp(target, 0.35) + bend
	tween.tween_method(_fly.bind(chip, start, over, target), 0.0, 1.0, duration).set_delay(delay).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)


static func _fly(t: float, chip: Control, from: Vector2, over: Vector2, to: Vector2) -> void:
	chip.visible = t > 0.0 and t < 1.0
	chip.global_position = from.lerp(over, t).lerp(over.lerp(to, t), t) - chip.size * 0.5
	chip.scale = Vector2.ONE * lerpf(1.15, 0.7, t)
	chip.rotation = t * 5.0
