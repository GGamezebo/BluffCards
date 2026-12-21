extends Control

## Keep the hint on the fan, with all three cards equally available underneath.
var _elapsed := 0.0


func _ready() -> void:
	visibility_changed.connect(_sync)
	_sync()


func _sync() -> void:
	_elapsed = 0.0
	set_process(is_visible_in_tree())


func _process(delta: float) -> void:
	var cards := $"../Backs/Cards"
	if cards.get_child_count() == 0:
		return
	var left := cards.get_child((cards.get_child_count() - 1) / 2) as Control
	var right := cards.get_child(cards.get_child_count() / 2) as Control
	var foot := (left.get_transform() * (left.size * Vector2(0.5, 1.0))).lerp(
		right.get_transform() * (right.size * Vector2(0.5, 1.0)), 0.5)
	_elapsed += delta
	$Hint.position = foot - $Hint.size * 0.5 + Vector2(0, 5.0 * sin(_elapsed * 3.5))
