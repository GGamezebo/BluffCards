class_name ContractsRow
extends Button

## The plaque between the hero art and the tables: «Контракты дня», an envelope, a diamond per goal, chevron;
## a tap opens the window. While the chest waits to be opened a soft light passes over the envelope.
## The same letter brings news (`Notices`): for a few seconds the words slide in instead of the contracts,
## a tap then opens what they tell of.

## A tap: "contracts" or the target of the news on show.
signal ev_open(target: String)

@export var contracts: DailyContracts
@export var notices: Notices
@export_group("Nodes")
@export var gems: GemRow
@export var envelope: Control
@export var glow: CanvasItem
@export var chevron: CanvasItem
## Two pages in one clipped place: the contracts and the news.
@export var pages: Control
@export var contracts_page: Control
@export var news_label: Label
@export_group("Feel")
@export var glint_every_sec: float = 2.6
@export var glint_sec: float = 0.9
@export var glint_scale: float = 1.08

## The first time the row stands in the menu, right after the lesson.
@export var arrive_sec: float = 0.6
@export var arrive_from: float = 0.86
## News: how long one stays, how long the pages slide, how high the envelope hops when it comes.
@export var news_sec: float = 4.5
@export var slide_sec: float = 0.35
@export var hop: float = 1.16

var _glint: Tween
var _sliding: Tween
## The news on show, {} = the contracts.
var _news: Dictionary = {}


func _ready() -> void:
	contracts.changed.connect(_render)
	notices.ev_pushed.connect(_next_news)
	visibility_changed.connect(_wake)
	visibility_changed.connect(_next_news)
	pressed.connect(_on_pressed)
	_render()
	_next_news()


func _exit_tree() -> void:
	contracts.changed.disconnect(_render)
	notices.ev_pushed.disconnect(_next_news)


## Leave room for the gift without moving the tables below the row.
func set_compact(compact: bool) -> void:
	if chevron.visible != compact:
		return
	chevron.visible = not compact
	envelope.custom_minimum_size.x = 64 if compact else 102
	envelope.pivot_offset.x = envelope.custom_minimum_size.x / 2
	var title: Label = contracts_page.get_node("Title")
	var row: HBoxContainer = pages.get_parent()
	row.add_theme_constant_override("separation", 10 if compact else 18)
	contracts_page.add_theme_constant_override("separation", 10 if compact else 18)
	if compact:
		title.add_theme_font_size_override("font_size", 29)
	else:
		title.remove_theme_font_size_override("font_size")


func _on_pressed() -> void:
	if _news.is_empty():
		ev_open.emit("contracts")
		return
	var target: String = _news["target"]
	_end_news()
	if not target.is_empty():
		ev_open.emit(target)


func is_telling() -> bool:
	return not _news.is_empty()


func _next_news() -> void:
	if not _news.is_empty() or not is_visible_in_tree():
		return
	_news = notices.take()
	if _news.is_empty():
		return
	news_label.text = _news["text"]
	accessibility_name = _news["text"]
	_slide(contracts_page, news_label)
	_sliding.tween_property(chevron, "modulate:a", 0.0 if str(_news["target"]).is_empty() else 1.0, slide_sec)
	if _glint == null:
		_sliding.tween_property(envelope, "scale", Vector2.ONE, slide_sec * 1.6).from(Vector2.ONE * hop).set_trans(Tween.TRANS_BACK)
		_sliding.tween_property(glow, "modulate:a", 0.0, glint_sec).from(1.0)
	_sliding.chain().tween_interval(news_sec)
	_sliding.chain().tween_callback(_end_news)


func _end_news() -> void:
	_news = {}
	_slide(news_label, contracts_page)
	_sliding.tween_property(chevron, "modulate:a", 1.0, slide_sec)
	_sliding.chain().tween_callback(_next_news)
	_render()


## One page leaves upwards, the other comes from below; the plaque itself keeps its size.
func _slide(from: Control, to: Control) -> void:
	if _sliding != null:
		_sliding.kill()
	from.show()
	to.show()
	envelope.scale = Vector2.ONE
	_sliding = create_tween().set_parallel().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	_sliding.tween_property(from, "position:y", -pages.size.y, slide_sec).from(0.0)
	_sliding.tween_property(from, "modulate:a", 0.0, slide_sec * 0.7)
	_sliding.tween_property(to, "position:y", 0.0, slide_sec).from(pages.size.y)
	_sliding.tween_property(to, "modulate:a", 1.0, slide_sec)


func _render() -> void:
	gems.show_done(contracts.done(), true)
	if _news.is_empty():
		accessibility_name = tr("Контракты дня · %d/%d") % [contracts.done().count(true), contracts.goals.size()]
	_wake()


## Here it is: the row swells into place once, with a light over the envelope.
func arrive() -> void:
	pivot_offset = size * 0.5
	var tween := create_tween().set_parallel()
	tween.tween_property(self, "modulate:a", 1.0, arrive_sec * 0.5).from(0.0)
	tween.tween_property(self, "scale", Vector2.ONE, arrive_sec).from(Vector2.ONE * arrive_from).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	if _glint == null:
		tween.tween_property(glow, "modulate:a", 0.0, glint_sec).from(1.0).set_delay(arrive_sec * 0.5)


func _wake() -> void:
	var on := contracts.can_open_chest() and is_visible_in_tree()
	if on == (_glint != null):
		return
	if _glint != null:
		_glint.kill()
		_glint = null
	glow.modulate.a = 0.0
	envelope.scale = Vector2.ONE
	if not on:
		return
	_glint = create_tween().set_loops().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_glint.tween_property(glow, "modulate:a", 1.0, glint_sec * 0.4)
	_glint.parallel().tween_property(envelope, "scale", Vector2.ONE * glint_scale, glint_sec * 0.4)
	_glint.tween_property(glow, "modulate:a", 0.0, glint_sec * 0.6)
	_glint.parallel().tween_property(envelope, "scale", Vector2.ONE, glint_sec * 0.6)
	_glint.tween_interval(glint_every_sec)
