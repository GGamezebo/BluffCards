class_name GemRow
extends HBoxContainer

## Three diamonds of «Контракты дня», one per goal in their order: a gold outline, an emerald with a check
## once the goal is done.

@export var gems: Array[TextureRect] = []
@export var open_gem: Texture2D
@export var done_gem: Texture2D
@export var pop_scale: float = 1.45
@export var pop_sec: float = 0.36

var _done: Array[bool] = []


func show_done(done: Array[bool], animate: bool = false) -> void:
	for i in gems.size():
		var lit := i < done.size() and done[i]
		var fresh := lit and not (i < _done.size() and _done[i])
		gems[i].texture = done_gem if lit else open_gem
		if fresh and animate and is_inside_tree():
			var gem := gems[i]
			gem.pivot_offset = gem.size * 0.5
			var tween := gem.create_tween().set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
			tween.tween_property(gem, "scale", Vector2.ONE, pop_sec).from(Vector2.ONE * pop_scale)
	_done = done.duplicate()
