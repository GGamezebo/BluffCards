class_name AwardStrip
extends VBoxContainer

## «Бонусы мастерства» of one player under their row: a sign and «+N» per kind; a tap or focus explains
## it in a few words. The own row also splits its chips: «За место +15 · Бонусы +8». Hidden without awards.

@export var looks: AwardSet
@export var badge_scene: PackedScene
@export_group("Nodes")
@export var split: Control
@export var place_value: Label
@export var bonus_value: Label
@export var badges: Container
@export var hint: ResultHint
@export var hide_timer: Timer
@export_group("Feel")
@export var glint_scale: float = 1.22
@export var glint_sec: float = 0.8

var _items: Array[Dictionary] = []


func _ready() -> void:
	hide_timer.timeout.connect(hint.hide)


## `total` = all chips of the own row, -1 for the others.
func setup(items: Array[Dictionary], total: int) -> void:
	_items = items
	visible = not items.is_empty()
	hint.hide()
	for child in badges.get_children():
		badges.remove_child(child)
		child.queue_free()
	if items.is_empty():
		return
	var bonus := AwardSet.total(items)
	split.visible = total >= bonus
	place_value.text = "+%d" % (total - bonus)
	bonus_value.text = "+%d" % bonus
	for i in items.size():
		var badge := badge_scene.instantiate() as Button
		badges.add_child(badge)
		(badge.get_node("Pair/Icon") as TextureRect).texture = _look(i).icon
		(badge.get_node("Pair/Count") as Label).text = "+%d" % int(items[i]["coins"])
		badge.accessibility_name = _words(i)
		badge.pressed.connect(_explain.bind(i))
		badge.focus_entered.connect(_on_focus.bind(i))
		badge.focus_exited.connect(hint.hide)


func is_empty() -> bool:
	return _items.is_empty()


## One soft flash of this kind's sign.
func glint(id: String) -> void:
	for i in _items.size():
		if str(_items[i].get("id", "")) != id:
			continue
		var icon := badges.get_child(i).get_node("Pair/Icon") as TextureRect
		icon.pivot_offset = icon.size * 0.5
		var tween := icon.create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
		tween.tween_property(icon, "scale", Vector2.ONE * glint_scale, glint_sec * 0.35)
		tween.parallel().tween_property(icon, "modulate", Color(1.5, 1.4, 1.2), glint_sec * 0.35)
		tween.tween_property(icon, "scale", Vector2.ONE, glint_sec * 0.65)
		tween.parallel().tween_property(icon, "modulate", Color.WHITE, glint_sec * 0.65)


func _look(index: int) -> AwardLook:
	return looks.of(str(_items[index].get("id", "")))


func _words(index: int) -> String:
	return _look(index).words(int(_items[index].get("count", 1)), int(_items[index]["coins"]))


## Only focus moved by keys explains by itself: a finger put down may be the start of a swipe.
func _on_focus(index: int) -> void:
	if (badges.get_child(index) as Button).has_focus(true):
		_explain(index)


func _explain(index: int) -> void:
	hint.text = _words(index)
	hint.present(badges.get_child(index))
	hide_timer.start()
