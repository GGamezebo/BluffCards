extends ModalDialog

signal ev_seen(recipient: String, season: int)

const GRADES := ["Легендарная", "Бриллиантовая", "Золотая", "Серебряная", "Бронзовая", "Участник"]
const COLORS := ["ffcb58", "78e6ff", "ffdc86", "c7dce9", "e49159", "7dd8ac"]
const SEALED := preload("res://assets/art/noir/club_gift/closed.tres")
const GOLD := preload("res://assets/art/noir/club_gift/gold.tres")
const OPEN := preload("res://assets/art/noir/club_gift/open.tres")
const CHIPS := preload("res://src/features/sfx/reward_chips.tres")
const TILT := preload("res://src/common/tilt.tres")

@onready var hero: TextureRect = $Center/Panel/Box/Content/Stage/Hero
@onready var rays: TextureRect = $Center/Panel/Box/Content/Stage/Rays
@onready var summary: Label = $Center/Panel/Box/Content/Summary
@onready var hint: Label = $Center/Panel/Box/Content/Hint
@onready var tiers: VBoxContainer = $Center/Panel/Box/Content/Tiers
var recipient := ""
var _result := {}
var _demo := false
var _opening: Tween
var _highlight := -1
var _forecast := {}
@onready var history: ScrollContainer = $Center/Panel/Box/Content/History


func _grade(index: int) -> void:
	var dye := hero.material as ShaderMaterial
	dye.set_shader_parameter("graded", index >= 0)
	if index >= 0:
		dye.set_shader_parameter("paper", Color(["ad3863","147ee5","188f73","626999","a34928","418994"][index]))
		dye.set_shader_parameter("ribbon", Color(COLORS[index]))



func _ready() -> void:
	super()
	hero.offset_transform_enabled = true
	rays.offset_transform_enabled = true
	for i in tiers.get_child_count():
		var line := tiers.get_child(i) as Control
		line.draw.connect(_paint_tier.bind(line, i))
	visibility_changed.connect(_watch)
	ev_primary.connect(_act)
	ev_secondary.connect(_history)
	ev_closed.connect(_closed)
	_watch()


func _paint_tier(line: Control, index: int) -> void:
	if index == _highlight:
		var rect := Rect2(Vector2(-8, 0), line.size + Vector2(16, 0))
		line.draw_rect(rect, Color(COLORS[index], 0.19))
		line.draw_rect(rect, Color(COLORS[index], 0.8), false, 2.0)


func _watch() -> void:
	TILT.watch(self, is_visible_in_tree())
	set_process(is_visible_in_tree())


func _exit_tree() -> void:
	TILT.watch(self, false)


func _process(_delta: float) -> void:
	hero.offset_transform_position = TILT.lean * Vector2(14, 8)
	rays.offset_transform_position = -hero.offset_transform_position


func _history() -> void:
	if not tiers.visible:
		forecast(_forecast)
		return
	var list := history.get_node("List")
	for child in list.get_children():
		list.remove_child(child)
		child.queue_free()
	var rows: Array = _forecast.get("history", [])
	for entry: Dictionary in rows:
		var line := Label.new()
		line.add_theme_font_size_override("font_size", 26)
		line.add_theme_color_override("font_color", Color("ffda89") if entry.chips > 0 else Color("e2dacb"))
		var place := "Без допуска"
		if entry.pending:
			place = "Подводим итоги"
		elif entry.rank > 0:
			place = "%d/%d" % [entry.rank, entry.total]
		if entry.top > 0:
			place += " · Топ %d%%" % entry.top
		line.text = "№%d   %s" % [entry.season, place]
		if entry.chips > 0:
			line.text += "   +%s" % Cards.chips(int(entry.chips))
		line.text += "\nТурниры %d · Престиж %d" % [entry.games, entry.points]
		if entry.king:
			line.text += "\nКороль сезона"
		line.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		list.add_child(line)
		list.add_child(HSeparator.new())
	hero.get_parent().hide()
	summary.hide()
	tiers.hide()
	history.custom_minimum_size.y = minf(490, rows.size() * 134.0)
	history.scroll_vertical = 0
	history.visible = not rows.is_empty()
	history.scroll_vertical = 0
	hint.text = "Последние 12 сезонов" if history.visible else "Здесь появятся итоги ваших сезонов"
	open_dialog("История сезонов", "", "Понятно", "Назад")


func forecast(data: Dictionary) -> void:
	_forecast = data
	history.hide()
	summary.show()
	_result = {}
	_demo = false
	recipient = ""
	var standing: Dictionary = data.standing if data.get("standing") is Dictionary else {}
	var top := int(standing.get("top", 0))
	_highlight = -1
	hero.get_parent().show()
	tiers.show()
	hero.texture = GOLD if top == 1 else SEALED
	rays.modulate = Color("ddae60", 0.45)
	for i in tiers.get_child_count():
		var row := tiers.get_child(i) as HBoxContainer
		row.visible = i < data.tiers.size()
		if row.visible:
			var tier: Dictionary = data.tiers[i]
			var active := int(tier.top) == top
			row.get_node("Top").text = ("◆ " if active else "") + "Топ %d%%" % tier.top
			row.get_node("Grade").text = GRADES[i]
			row.get_node("Chips").text = Cards.chips(int(tier.chips))
			for label: Label in row.get_children():
				label.add_theme_color_override("font_color", Color("fff4d9") if active else Color("dbcdb5"))
			row.queue_redraw()
			if active:
				_highlight = i
				rays.modulate = Color(COLORS[i], 0.85)
	summary.text = "Прогноз · +%s" % Cards.chips(int(standing.chips)) if top else "Фишки за сезон"
	if data.season < data.starts:
		hint.text = "Награды с сезона №%d" % data.starts
	elif data.paid < data.required:
		hint.text = "Платные турниры · %d/%d" % [data.paid, data.required]
	elif standing.is_empty():
		hint.text = "Заработайте престиж в турнире"
	elif standing.king:
		hint.text = "1 место · титул «Король сезона»"
	elif standing.target > 0:
		hint.text = "До топ %d%% · ещё %d престижа" % [standing.target, standing.need]
		summary.text = "Топ %d%% · +%s" % [top, Cards.chips(int(standing.chips))] if top else "Пока вне топ 50%"
	else:
		hint.text = "Место среди участников · %d" % standing.rank
	_grade(_highlight)
	open_dialog("Награды сезона", "", "Понятно", "История")


func present(data: Dictionary, user: String, demo := false) -> void:
	history.hide()
	summary.show()
	_result = data.duplicate(true)
	recipient = user
	_demo = demo
	tiers.hide()
	hero.get_parent().visible = data.chips > 0
	hero.texture = GOLD if data.king else SEALED
	var index := [1, 5, 10, 20, 35, 50].find(int(data.top))
	_grade(index)
	rays.modulate = Color(COLORS[index], 0.85) if index >= 0 else Color.WHITE
	summary.text = "%d место" % data.rank
	if data.top > 0:
		summary.text += " · Топ %d%%" % data.top
	hint.text = "Предпросмотр Dev" if demo else "Чемпионы"
	if data.chips <= 0:
		hint.text = "Титул «Король сезона»" if data.king else "Вне призовой зоны"
	if demo and data.season == 0:
		hint.text = "Тестовая выплата"
	open_dialog("Сезон №%d" % data.season if data.season else "Проверка Dev", "", "Открыть" if data.chips > 0 else "Понятно")


func _act() -> void:
	if _result.is_empty() or _result.chips <= 0 or hero.texture == OPEN:
		close()
		return
	_grade(-1)
	hero.texture = OPEN
	var amount := int(_result.chips)
	summary.text = "+%s фишек" % Cards.chips(amount) if amount else "Сезон завершён"
	hint.text = "Титул «Король сезона»" if _result.king else ("Предпросмотр Dev" if _demo else "Чемпионы")
	if _demo and _result.season == 0:
		hint.text = "Начислено на баланс"
	primary_button.text = "Понятно"
	hero.pivot_offset = hero.size * 0.5
	hero.scale = Vector2.ONE * 0.78
	_opening = create_tween()
	_opening.tween_property(hero, "scale", Vector2.ONE, 0.38).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	if amount:
		$Sfx.play(CHIPS)


func _closed() -> void:
	if _opening:
		_opening.kill()
	hero.scale = Vector2.ONE
	if not _demo and not _result.is_empty() and not recipient.is_empty():
		ev_seen.emit(recipient, int(_result.season))
	_result = {}
	recipient = ""
