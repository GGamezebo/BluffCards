extends Node

## Presentation only: short arrivals and tactile feedback, never idle animation loops.
@export var pages: Array[NodePath] = []
@export var safe_column: Control
var _tweens: Dictionary = {}

func _ready() -> void:
	_bind_branch(get_parent())
	for path in pages:
		var page := get_node(path) as Control
		page.visibility_changed.connect(func() -> void:
			if page.is_visible_in_tree():
				_arrive(page)
		)
		if page.is_visible_in_tree():
			_arrive(page)
	if safe_column != null:
		get_viewport().size_changed.connect(_insets)
		_insets()

func _insets() -> void:
	var top := 16.0
	var bottom := 16.0
	var left := 0.0
	var right := 0.0
	if OS.has_feature("mobile"):
		var safe := DisplayServer.get_display_safe_area()
		var window := DisplayServer.window_get_size()
		var canvas := get_viewport().get_visible_rect().size
		var ratio := canvas / Vector2(maxi(1, window.x), maxi(1, window.y))
		if safe.has_area():
			top = maxf(top, safe.position.y * ratio.y)
			bottom = maxf(bottom, (window.y - safe.end.y) * ratio.y)
			left = maxf(left, safe.position.x * ratio.x)
			right = maxf(right, (window.x - safe.end.x) * ratio.x)
	safe_column.offset_top = top
	safe_column.offset_bottom = -bottom
	safe_column.offset_left = left
	safe_column.offset_right = -right

func _arrive(page: Control) -> void:
	var key := page.get_instance_id()
	if _tweens.has(key) and is_instance_valid(_tweens[key]):
		(_tweens[key] as Tween).kill()
	page.modulate.a = 0.0
	var tween := create_tween()
	_tweens[key] = tween
	tween.tween_property(page, "modulate:a", 1.0, 0.24).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)

func _bind_branch(node: Node) -> void:
	if not is_instance_valid(node) or node.is_queued_for_deletion():
		return
	if node.has_meta("ui_motion_bound"):
		return
	node.set_meta("ui_motion_bound", true)
	if node is BaseButton and not node is CardFace and not node is CardBack and not node is TableSeat:
		var button := node as BaseButton
		button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		button.button_down.connect(_feedback.bind(button, 0.88))
		button.button_up.connect(_feedback.bind(button, 1.0))
		button.mouse_entered.connect(_feedback.bind(button, 1.08))
		button.mouse_exited.connect(_feedback.bind(button, 1.0))
		button.tree_exited.connect(_drop_feedback.bind(button.get_instance_id()))
	for child in node.get_children():
		_bind_branch(child)
	node.child_entered_tree.connect(func(child: Node) -> void: _bind_later.call_deferred(weakref(child)))

func _bind_later(reference: WeakRef) -> void:
	var node := reference.get_ref() as Node
	if node != null:
		_bind_branch(node)

func _feedback(button: BaseButton, brightness: float) -> void:
	if not is_instance_valid(button) or (button.disabled and brightness != 1.0):
		return
	var key := button.get_instance_id()
	if _tweens.has(key) and is_instance_valid(_tweens[key]):
		(_tweens[key] as Tween).kill()
	var tween := button.create_tween()
	_tweens[key] = tween
	tween.tween_property(button, "self_modulate", Color(brightness, brightness, brightness), 0.14)

func _drop_feedback(key: int) -> void:
	if _tweens.has(key):
		if is_instance_valid(_tweens[key]):
			(_tweens[key] as Tween).kill()
		_tweens.erase(key)
