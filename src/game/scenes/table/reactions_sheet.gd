class_name ReactionsSheet
extends Control

## «Реакции за столом»: a compact panel over the chat button with «Частые» (one tap) and «Ещё», which
## opens the same panel up to the categories Фразы / Эмоции / Броски. An emotion or a phrase is sent
## at once; a throw asks the table to aim at a portrait. No free text.

## Send an emotion or a phrase.
signal ev_react(kind: String, id: int)
## A throw was picked: the table aims it at a portrait.
signal ev_aim(id: int)

@export var reaction_set: ReactionSet
@export var panel: Control
@export var quick: QuickReactions
@export var more_button: Button
## Categories, shown once «Ещё» is pressed.
@export var full_box: Control
@export var tabs: Segmented
@export var grid: GridContainer
@export var option_scene: PackedScene
@export var chip_scene: PackedScene
@export_group("Place")
## Widest panel, px; narrower screens keep `edge` on both sides.
@export var max_width: float = 640.0
@export var edge: float = 16.0
## Gap between the panel and the chat button under it.
@export var gap: float = 12.0
## «Ещё» fades the categories in over this time.
@export var expand_sec: float = 0.2

const KINDS: Array[String] = ["phrase", "emoji", "throw"]

var _kind: String = "phrase"
var _expanded: bool = false
## Where the chat button is now (global rect), asked again on every re-place.
var _anchor_of: Callable
var _owns: Callable


func _ready() -> void:
	tabs.ev_selected.connect(func(i: int) -> void:
		_kind = KINDS[i]
		_rebuild_grid()
		_place.call_deferred())
	quick.ev_pick.connect(_pick)
	more_button.pressed.connect(func() -> void: _set_expanded(not _expanded, true))
	resized.connect(_replace)
	panel.minimum_size_changed.connect(_replace)


## Opens over the chat button (`anchor_of` returns its global rect, empty = centred at the bottom)
## with «Частые» = `icons` + `phrases` keys. `owns` (key of a reward → bool) opens the earned reactions.
func open_sheet(icons: Array[String], phrases: Array[String], anchor_of: Callable = Callable(), owns: Callable = Callable()) -> void:
	_anchor_of = anchor_of
	_owns = owns
	quick.setup(icons, phrases, reaction_set)
	_set_expanded(_expanded, false)
	show()
	_place.call_deferred()


func _replace() -> void:
	if visible:
		_place.call_deferred()


func expanded() -> bool:
	return _expanded


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		hide()
		accept_event()


func _unhandled_input(event: InputEvent) -> void:
	if visible and event.is_action_pressed("ui_cancel"):
		hide()
		get_viewport().set_input_as_handled()


func _pick(kind: String, id: int) -> void:
	hide()
	if kind == "throw":
		ev_aim.emit(id)
	else:
		ev_react.emit(kind, id)


func _set_expanded(on: bool, animate: bool) -> void:
	_expanded = on
	more_button.text = "Свернуть ▴" if on else "Ещё ▾"
	full_box.visible = on
	if on:
		tabs.select(KINDS.find(_kind))
		_rebuild_grid()
		if animate:
			full_box.modulate.a = 0.0
			create_tween().tween_property(full_box, "modulate:a", 1.0, expand_sec)
	_place.call_deferred()


func _rebuild_grid() -> void:
	for child in grid.get_children():
		grid.remove_child(child)
		child.queue_free()
	var phrases := _kind == "phrase"
	grid.columns = 2 if phrases else 4
	for id in reaction_set.open_ids(_kind, _owns):
		var option := (option_scene if phrases else chip_scene).instantiate() as Button
		grid.add_child(option)
		option.text = reaction_set.text(_kind, id)
		option.icon = reaction_set.icon(_kind, id)
		option.size_flags_horizontal = Control.SIZE_EXPAND_FILL if phrases else Control.SIZE_SHRINK_CENTER
		option.pressed.connect(_pick.bind(_kind, id))


## The panel stands over the chat button, right edges together (centred when there is no button),
## kept on screen; it grows upwards.
func _place() -> void:
	var width := minf(max_width, size.x - 2.0 * edge)
	panel.size = Vector2(width, 0.0)
	panel.reset_size()
	panel.size.x = width
	var anchor: Rect2 = _anchor_of.call() if _anchor_of.is_valid() else Rect2()
	var local := get_global_transform().affine_inverse() * anchor
	var right := local.end.x if anchor.has_area() else (size.x + width) * 0.5
	var bottom := local.position.y - gap if anchor.has_area() else size.y - edge
	var x := clampf(right - width, edge, maxf(edge, size.x - edge - width))
	var y := clampf(bottom - panel.size.y, edge, maxf(edge, size.y - edge - panel.size.y))
	panel.position = Vector2(x, y)
