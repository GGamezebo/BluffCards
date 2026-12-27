class_name ContractTicket
extends Button

## One goal of the day: sign, short title, bar, N/M, chips. A tap or a focus moved by keys asks for the
## condition (`ev_explain`); a done ticket turns green with a stamp.

signal ev_explain(anchor: Control, text: String)

@export var looks: ContractSet
@export_group("Nodes")
@export var panel: Panel
@export var panel_done: Panel
@export var icon_rect: TextureRect
@export var title: Label
@export var bar: GoalBar
@export var count: Label
@export var coins: Label
@export var stamp: TextureRect
@export_group("Feel")
@export var fill_sec: float = 0.55
@export var stamp_sec: float = 0.32
@export var stamp_scale: float = 2.1

signal ev_stamped

var _goal: Dictionary = {}
var _tween: Tween


func _ready() -> void:
	pressed.connect(_explain)
	focus_entered.connect(func() -> void:
		if has_focus(true):
			_explain())


## `animate` = the same goal has grown on screen: the bar runs there and the stamp falls.
func show_goal(goal: Dictionary, animate: bool = false) -> void:
	var from := int(_goal.get("have", 0)) if _goal.get("id") == goal.get("id") else -1
	_goal = goal
	var look := looks.of(str(goal["kind"]))
	icon_rect.texture = look.icon
	title.text = look.title_of(goal)
	coins.text = "+%d" % int(goal["coins"])
	accessibility_name = "%s · %s" % [title.text, look.hint_of(goal)]
	if _tween != null:
		_tween.kill()
	var have := int(goal["have"])
	var was_done := from >= int(goal["need"])
	if not animate or from < 0 or have <= from or was_done or not is_inside_tree():
		_show_have(have)
		_show_done(DailyContracts.is_done(goal))
		return
	_show_have(from)
	_show_done(false)
	_tween = create_tween().set_trans(Tween.TRANS_SINE)
	_tween.tween_method(_show_have, float(from), float(have), fill_sec)
	if DailyContracts.is_done(goal):
		_tween.tween_callback(_show_done.bind(true))
		_tween.tween_callback(ev_stamped.emit)
		_tween.tween_property(stamp, "scale", Vector2.ONE, stamp_sec).from(Vector2.ONE * stamp_scale).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		_tween.parallel().tween_property(panel_done, "modulate:a", 1.0, stamp_sec).from(0.0)


func _show_have(have: float) -> void:
	var need := int(_goal["need"])
	bar.setup(need, have)
	count.text = "%d/%d" % [mini(floori(have + 0.001), need), need]


func _show_done(done: bool) -> void:
	stamp.visible = done
	stamp.pivot_offset = stamp.custom_minimum_size * 0.5
	stamp.scale = Vector2.ONE
	panel_done.visible = done
	panel_done.modulate.a = 1.0


func _explain() -> void:
	if not _goal.is_empty():
		ev_explain.emit(icon_rect, looks.of(str(_goal["kind"])).hint_of(_goal))
