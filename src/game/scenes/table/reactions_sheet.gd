class_name ReactionsSheet
extends Control

## «Реакции за столом»: one bottom sheet of a stable height just above the chat button, a fixed handle
## on top and one vertical scroll under it: six amber emotions, then the teasing (garnet) and pleasing
## (jade) throws on one line split by a gold divider, four teal phrases in two columns (each category
## ranked by its real use), and below them the full catalog. An emotion or a phrase is sent at once; a
## throw asks the table to aim at a portrait. A tap beside the sheet closes it. No free text.

## Send an emotion or a phrase.
signal ev_react(kind: String, id: int)
## A throw was picked: the table aims it at a portrait.
signal ev_aim(id: int)

@export_group("Nodes")
@export var reaction_set: ReactionSet
@export var panel: Control
@export var scroll: ScrollContainer
@export var emoji_row: Container
@export var tease_row: Container
@export var treat_row: Container
@export var phrase_row: Container
## Catalog under the frequent rows.
@export var catalog: Control
@export var option_scene: PackedScene
@export var chip_scene: PackedScene
@export var row_scene: PackedScene
@export_group("Rows")
@export_range(1, 6) var emoji_slots: int = 6
@export_range(1, 6) var tease_slots: int = 3
@export_range(1, 6) var treat_slots: int = 3
@export_range(1, 8) var phrase_slots: int = 4
@export_group("Looks")
@export var emoji_look: StringName = &"NoirReactionChipAmber"
@export var tease_look: StringName = &"NoirReactionChipGarnet"
@export var treat_look: StringName = &"NoirReactionChipJade"
@export var phrase_look: StringName = &"NoirPhraseButtonTeal"
@export_group("Place")
## Widest sheet, px; narrower screens keep `edge` on both sides (the sheet is always centred).
@export var max_width: float = 740.0
@export var edge: float = 18.0
## Gap between the sheet and the chat button under it.
@export var gap: float = 14.0
## Height of the scrolled part: the frequent rows and a peek of the catalog under them.
@export var scroll_height: float = 500.0
## The least height of the scrolled part on a very low screen.
@export var min_scroll_height: float = 260.0
## A press right after a scroll gesture is not a tap, ms.
@export var scroll_guard_msec: int = 150
@export_group("Entrance")
@export var enter_sec: float = 0.16
@export var enter_rise: float = 24.0

var _anchor_of: Callable
var _owns: Callable
var _usage: ReactionUsage
var _scrolling := false
var _scroll_end_msec := -100000
var _tween: Tween


func _ready() -> void:
	scroll.scroll_started.connect(func() -> void: _scrolling = true)
	scroll.scroll_ended.connect(func() -> void:
		_scrolling = false
		_scroll_end_msec = Time.get_ticks_msec())
	resized.connect(_replace)


## Opens over the chat button (`anchor_of` returns its global rect, empty = centred at the bottom).
## `owns` (key of a reward → bool) opens the earned reactions; `usage` ranks every category, without
## it `icons` + `phrases` (`kind:id` keys) lead each row.
func open_sheet(icons: Array[String], phrases: Array[String], anchor_of: Callable = Callable(), owns: Callable = Callable(), usage: ReactionUsage = null) -> void:
	_anchor_of = anchor_of
	_owns = owns
	_usage = usage
	_build(icons + phrases)
	scroll.scroll_vertical = 0
	show()
	_place.call_deferred(true)


## Every button of the frequent rows, in order.
func quick_buttons() -> Array[Button]:
	var out: Array[Button] = []
	for row: Container in [emoji_row, tease_row, treat_row, phrase_row]:
		out.append_array(_buttons_of(row))
	return out


## Every button of the catalog part, in order.
func catalog_buttons() -> Array[Button]:
	var out: Array[Button] = []
	for section in catalog.get_children():
		if section is ReactionRow and not section.is_queued_for_deletion():
			out.append_array((section as ReactionRow).buttons())
	return out


func _replace() -> void:
	if visible:
		_place.call_deferred(false)


## A press beside the sheet (the sheet itself stops presses) closes it.
func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		hide()
		accept_event()


func _unhandled_input(event: InputEvent) -> void:
	if visible and event.is_action_pressed("ui_cancel"):
		hide()
		get_viewport().set_input_as_handled()


func _pick(kind: String, id: int) -> void:
	if _scrolling or Time.get_ticks_msec() - _scroll_end_msec < scroll_guard_msec:
		return
	hide()
	if kind == "throw":
		ev_aim.emit(id)
	else:
		ev_react.emit(kind, id)


func _build(hint: Array[String]) -> void:
	var phrases := reaction_set.open_ids("phrase", _owns)
	var emoji := reaction_set.open_ids("emoji", _owns)
	var tease: Array[int] = []
	var treat: Array[int] = []
	for id in reaction_set.open_ids("throw", _owns):
		var positive := reaction_set.throw_look(id).category == ThrowLook.Category.POSITIVE
		(treat if positive else tease).append(id)
	_fill(emoji_row, "emoji", _top(emoji, "emoji", hint, emoji_slots), emoji_look, true)
	_fill(tease_row, "throw", _top(tease, "throw", hint, tease_slots), tease_look, false)
	_fill(treat_row, "throw", _top(treat, "throw", hint, treat_slots), treat_look, false)
	_fill(phrase_row, "phrase", _top(phrases, "phrase", hint, phrase_slots), phrase_look, true)
	for section in catalog.get_children():
		catalog.remove_child(section)
		section.queue_free()
	if phrases.size() > phrase_slots:
		_section("Все фразы", "phrase", phrases, 2)
	if emoji.size() > emoji_slots:
		_section("Все эмоции", "emoji", emoji, 6)
	if tease.size() > tease_slots or treat.size() > treat_slots:
		_section("Позитивные броски", "throw", treat, 6, treat_look)
		_section("Негативные броски", "throw", tease, 6, tease_look)


## Most used first (`ReactionRanking`); with no usage the keys the owner passed lead.
func _top(ids: Array[int], kind: String, hint: Array[String], slots: int) -> Array[int]:
	if _usage != null:
		return ReactionRanking.top(ids, kind, _usage, slots)
	var out: Array[int] = []
	for key in hint:
		var id := ReactionUsage.id_of(key)
		if ReactionUsage.kind_of(key) == kind and ids.has(id) and not out.has(id):
			out.append(id)
	for id in ids:
		if not out.has(id):
			out.append(id)
	return out.slice(0, slots)


## `spread` = the buttons share the row's whole width (emotions over the line, phrases in their cells);
## else they keep their size (the throws, packed around the divider).
func _fill(row: Container, kind: String, ids: Array[int], look: StringName, spread: bool) -> void:
	for child in row.get_children():
		row.remove_child(child)
		child.queue_free()
	for id in ids:
		var button := _add_button(row, kind, id)
		button.theme_type_variation = look
		if not spread:
			button.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	row.visible = not ids.is_empty()


func _section(title: String, kind: String, ids: Array[int], columns: int, look: StringName = &"") -> void:
	var row := row_scene.instantiate() as ReactionRow
	catalog.add_child(row)
	row.setup(title, columns)
	for id in ids:
		var button := _add_button(row.grid, kind, id)
		if look != &"":
			button.theme_type_variation = look


func _add_button(row: Container, kind: String, id: int) -> Button:
	var phrase := kind == "phrase"
	var button := (option_scene if phrase else chip_scene).instantiate() as Button
	row.add_child(button)
	button.set_meta("reaction", ReactionUsage.key(kind, id))
	button.text = reaction_set.text(kind, id)
	button.icon = reaction_set.icon(kind, id)
	if phrase:
		button.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	else:
		button.size_flags_horizontal = Control.SIZE_EXPAND | Control.SIZE_SHRINK_CENTER
	# A finger dragging over a button must scroll (`ui.md`): the button and its parts pass touches on.
	button.mouse_filter = Control.MOUSE_FILTER_PASS
	for part: Control in button.find_children("*", "Control", true, false):
		part.mouse_filter = Control.MOUSE_FILTER_IGNORE
	button.pressed.connect(_pick.bind(kind, id))
	return button


func _buttons_of(row: Container) -> Array[Button]:
	var out: Array[Button] = []
	for child in row.get_children():
		if child is Button and not child.is_queued_for_deletion():
			out.append(child)
	return out


## The sheet stands over the chat button, right edges together (centred when there is no button).
## Its height is the rows plus a peek of the catalog, the same every time it opens and whatever is
## scrolled; the bottom edge is fixed, so nothing jumps.
func _place(enter: bool) -> void:
	if not visible:
		return
	var width := minf(max_width, size.x - 2.0 * edge)
	var anchor: Rect2 = _anchor_of.call() if _anchor_of.is_valid() else Rect2()
	var local := get_global_transform().affine_inverse() * anchor
	var bottom := local.position.y - gap if anchor.has_area() else size.y - edge
	# The scroll has a chosen height (never measured from rows that may not be settled yet); only a
	# short screen takes some of it back. The handle and the margins do not depend on the content.
	scroll.custom_minimum_size.y = scroll_height
	var chrome := panel.get_combined_minimum_size().y - scroll_height
	var room := bottom - edge - chrome
	scroll.custom_minimum_size.y = clampf(room, min_scroll_height, scroll_height)
	var height := chrome + scroll.custom_minimum_size.y
	panel.size = Vector2(width, height)
	panel.position = Vector2((size.x - width) * 0.5, maxf(edge, bottom - height))
	if enter:
		_enter(panel.position.y)


func _enter(rest_y: float) -> void:
	if _tween != null:
		_tween.kill()
	panel.modulate.a = 0.0
	panel.position.y = rest_y + enter_rise
	_tween = create_tween().set_parallel(true).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	_tween.tween_property(panel, "modulate:a", 1.0, enter_sec)
	_tween.tween_property(panel, "position:y", rest_y, enter_sec)
