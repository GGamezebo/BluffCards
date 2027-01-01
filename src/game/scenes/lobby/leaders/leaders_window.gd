class_name LeadersWindow
extends Control

## «Лидеры»: five club tables, everybody or friends only.
## The top with a podium, then the player: neighbours and what is left to the next place.
## Data = the answer of RPC bc_leaders; the last answer of every table is kept and shown at once
## while a fresh one loads. The first table comes ahead, in the quiet menu (`load_ahead`), the others once the
## player is here; with each come the portraits of its podium.

signal ev_request(board: String, scope: String)
signal ev_tournaments
signal ev_prize(data: Dictionary)

@onready var info: Button = $Margin/Box/Heading/Info
@onready var details: Label = $Margin/Box/Details
@onready var prize_button: Button = $Margin/Box/Header/Prize

const SCOPES: Array[String] = ["all", "friends"]

@export var boards: Array[LeaderboardStyle] = []
## One podium per board, same order.
@export var podiums: Array[Podium] = []
@export var row_scene: PackedScene
@export var my_row_scene: PackedScene
## Neighbours shown above and below the player in a low window (the server sends two).
@export var low_neighbours: int = 1
@export var low_height: float = 1150.0
## Size of the podium in a low window, so that the list keeps some rows.
@export_range(0.5, 1.0, 0.01) var low_podium_scale: float = 0.8
## Podium left of the list from this width on.
@export var wide_width: float = 1300.0
@export_group("Nodes")
@export var scope_switch: Segmented
@export var tabs: Segmented
@export var heading_label: Label
@export var season_left_label: Label
@export var scroll: ScrollContainer
@export var body: BoxContainer
@export var list: VBoxContainer
@export var note_label: Label
@export var dock: Control
@export var dock_title_row: Control
@export var dock_title: Label
@export var near_panel: Control
@export var near_list: VBoxContainer
@export var goal_label: Label
@export var join_box: Control
@export var join_label: Label
@export var tournaments_button: Button
@export var busts: BustPreload

## "board/scope" → last answer.
var _shown := ""
var _answers: Dictionary = {}
## Boards still to load ahead, one after another.
var _ahead: Array[String] = []


func _ready() -> void:
	info.toggled.connect(func(open: bool) -> void:
		details.visible = open
		info.text = "×" if open else "i")
	for i in boards.size():
		var button := tabs.row.get_child(i) as Button
		button.accessibility_name = tabs.options[i]
		button.tooltip_text = tabs.options[i]
		button.text = ""
		button.icon = boards[i].icon
		button.theme_type_variation = &"NoirTab"
		button.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
		button.expand_icon = true
		button.add_theme_constant_override("icon_max_width", 44)
	prize_button.pressed.connect(func() -> void:
		var data: Dictionary = _answers.get(_key(), {})
		if _style().board == "season" and data.get("prize") is Dictionary:
			ev_prize.emit(data.prize))
	scope_switch.ev_selected.connect(func(_index: int) -> void: _open_table())
	tabs.ev_selected.connect(func(_index: int) -> void: _open_table())
	tournaments_button.pressed.connect(func() -> void: ev_tournaments.emit())
	resized.connect(_on_resized)
	_on_resized()


func on_window_enter() -> void:
	_open_table()
	_ahead.clear()
	for style in boards:
		if style != _style():
			_ahead.append(style.board)


## The table the window opens with, asked before the player comes.
func load_ahead() -> void:
	if not _answers.has(_key()):
		ev_request.emit(_style().board, SCOPES[scope_switch.selected])


func _load_next() -> void:
	while not _ahead.is_empty():
		var board: String = _ahead.pop_front()
		if not _answers.has("%s/%s" % [board, SCOPES[0]]):
			ev_request.emit(board, SCOPES[0])
			return


func setup(data: Dictionary) -> void:
	var key := "%s/%s" % [data.get("board", ""), data.get("scope", "")]
	if data.has("error"):
		_ahead.clear() # no connection: every tab asks for itself
		if key == _key() and not _answers.has(key):
			_clear()
			note_label.text = "Не удалось загрузить таблицу. Проверьте связь и откройте её ещё раз."
			note_label.show()
		return
	var previous: Dictionary = _answers.get(key, {})
	_answers[key] = data
	_load_next()
	# On screen the podium loads its own portraits.
	if key != _key() or not is_visible_in_tree():
		var faces: Array[int] = []
		for row: Dictionary in data.get("rows", []).slice(0, podiums[0].places.size()):
			faces.append(int(row.get("avatar", 0)))
		busts.want(faces)
	if key != _key():
		return
	if (key == _shown and not previous.is_empty()
			and previous.get("rows") == data.get("rows") and previous.get("near") == data.get("near")):
		_render_heading(_style(), data.get("season", {}))
		prize_button.visible = _style().board == "season" and data.get("prize") is Dictionary
		_render_dock(data, _style())
		return
	_render()


## Another account must not see the tables of the previous one.
func forget() -> void:
	_answers.clear()
	_ahead.clear()
	_shown = ""


func _style() -> LeaderboardStyle:
	return boards[tabs.selected]


func _key() -> String:
	return "%s/%s" % [_style().board, SCOPES[scope_switch.selected]]


func _open_table() -> void:
	info.button_pressed = false
	scroll.scroll_vertical = 0
	if _shown != _key() or not _answers.has(_key()):
		_render()
	ev_request.emit(_style().board, SCOPES[scope_switch.selected])


func _on_resized() -> void:
	body.vertical = size.x < wide_width
	for podium in podiums:
		podium.card_scale = low_podium_scale if _is_low() and body.vertical else 1.0
	_trim_neighbours()


func _clear() -> void:
	for box: Node in [list, near_list]:
		for child in box.get_children():
			box.remove_child(child)
			child.queue_free()
	prize_button.hide()
	dock.hide()
	note_label.hide()


func _render() -> void:
	_shown = _key()
	var style := _style()
	var data: Dictionary = _answers.get(_key(), {})
	var rows: Array = data.get("rows", [])
	_clear()
	prize_button.visible = style.board == "season" and data.get("prize") is Dictionary
	_render_heading(style, data.get("season", {}))
	podiums[tabs.selected].setup(rows, style)
	for i in podiums.size():
		podiums[i].visible = i == tabs.selected
	for row: Dictionary in rows.slice(podiums[tabs.selected].places.size()):
		_add_row(list, row, style)
	if data.is_empty():
		note_label.text = "Загружаем таблицу…"
		note_label.show()
		return
	if rows.is_empty():
		note_label.text = style.empty_text
		note_label.show()
	for row: Dictionary in data.get("near", []):
		_add_row(near_list, row, style)
	_render_dock(data, style)


func _render_heading(style: LeaderboardStyle, season: Dictionary) -> void:
	var number := int(season.get("number", 0))
	heading_label.text = style.heading
	details.text = style.explanation
	$Margin/Box/Description.text = style.description
	season_left_label.visible = style.seasonal and number > 0
	season_left_label.text = time_left_text(int(season.get("ends_in_sec", 0)))


func _render_dock(data: Dictionary, style: LeaderboardStyle) -> void:
	var friends := scope_switch.selected == 1
	var mine: Variant = data.get("me")
	var near: Array = data.get("near", [])
	near_panel.visible = not near.is_empty()
	_trim_neighbours()
	join_box.visible = not mine is Dictionary
	tournaments_button.visible = style.board not in ["mastery", "streak"]
	join_label.text = style.join_text
	var meter: ProgressBar = $Margin/Box/Dock/Join/Qualification
	meter.hide()
	if style.board == "mastery" and data.has("qualification"):
		var q: Dictionary = data.qualification
		meter.max_value = q.required
		meter.value = q.games
		meter.visible = q.games < q.required
		join_label.text = tr("Публичные партии · %d/%d") % [q.games, q.required]
	goal_label.visible = mine is Dictionary
	if mine is Dictionary:
		goal_label.text = _goal_text(data, style, friends)
		if friends:
			dock_title.text = "◆ ВЫ СРЕДИ ДРУЗЕЙ ◆"
		elif near.is_empty():
			dock_title.text = tr("◆ ВЫ НА %d-М МЕСТЕ ◆") % int(mine.get("rank", 0))
		else:
			dock_title.text = "◆ ВЫ И СОСЕДИ ◆"
	else:
		dock_title.text = "◆ ДО РЕЙТИНГА ◆" if meter.visible else "◆ ВАС ПОКА НЕТ ◆"
	dock.show()


func _goal_text(data: Dictionary, style: LeaderboardStyle, friends: bool) -> String:
	var goal: Variant = data.get("goal")
	if style.board == "mastery":
		if data.has("qualification"):
			return tr("Партий за сезон · %d") % int(data.qualification.games)
		return tr("Доля побед · %s") % style.score_text(int(data.me.score))
	if style.board == "streak":
		return tr("Лучшая серия · %s") % Cards.counted(int(data.me.score), style.unit_forms)
	if goal is Dictionary:
		return tr("До %d-го места: %s") % [int(goal.get("place", 0)), Cards.counted(int(goal.get("need", 0)), style.unit_forms)]
	if not friends:
		return "Впереди вас никого нет"
	return "Вы впереди всех друзей" if (data.get("rows", []) as Array).size() > 1 else "Добавьте друзей, чтобы соревноваться"


func _add_row(box: Control, row: Dictionary, style: LeaderboardStyle) -> void:
	var line := (my_row_scene if bool(row.get("me", false)) else row_scene).instantiate() as LeaderRow
	line.set_meta(&"mine", bool(row.get("me", false)))
	box.add_child(line)
	line.setup(row, style)


func _is_low() -> bool:
	return size.y < low_height


## A low window keeps only the nearest neighbours, so the list above stays readable.
func _trim_neighbours() -> void:
	# The box with the gold row speaks for itself when there is little room.
	dock_title_row.visible = not (_is_low() and body.vertical and near_panel.visible)
	var at := -1
	for child in near_list.get_children():
		if child.get_meta(&"mine", false):
			at = child.get_index()
	for child in near_list.get_children():
		(child as Control).visible = not _is_low() or at < 0 or absi(child.get_index() - at) <= low_neighbours


## «Ещё 12 дней», «Ещё 5 часов», «Меньше часа».
static func time_left_text(seconds: int) -> String:
	@warning_ignore("integer_division")
	var hours := seconds / 3600
	@warning_ignore("integer_division")
	var days := hours / 24
	if days > 0:
		return TranslationServer.translate("Ещё %s") % Cards.counted(days, ["день", "дня", "дней"])
	return TranslationServer.translate("Ещё %s") % Cards.counted(hours, ["час", "часа", "часов"]) if hours > 0 else TranslationServer.translate("Меньше часа")
