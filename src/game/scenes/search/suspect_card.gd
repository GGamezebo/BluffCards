class_name SuspectCard
extends Control

## One card of the search fan: an ornate paper card with a stranger's silhouette (free seat) or the
## player's portrait (joined). The gold card is the one under the loupe. Changes flip the card over.

@export var body: Control
@export var paper: TextureRect
@export var figure: TextureRect
@export var portrait: Portrait
@export var glow: CanvasItem
@export var paper_texture: Texture2D
@export var gold_texture: Texture2D
## Stranger silhouettes (white art, tinted below).
@export var figures: Array[Texture2D] = []
## Gold card: shining paper, glow behind it.
@export var gold: bool = false:
	set(value):
		gold = value
		if is_node_ready():
			_paint()
@export var figure_tint := Color(0.3, 0.28, 0.25, 0.86)
@export var gold_figure_tint := Color(0.17, 0.12, 0.06, 0.92)
## Seconds of a flip (turn away + back) and of a silhouette cross-fade.
@export var flip_sec: float = 0.36
@export var fade_sec: float = 0.18

var _known := false
var _portrait_id := -1
var _figure_index := 0
var _tween: Tween


func _ready() -> void:
	body.pivot_offset_ratio = Vector2(0.5, 0.5)
	_paint()
	_show()


## A free seat: silhouette number `index` of `figures`.
func show_stranger(index: int, animate: bool = false) -> void:
	_change(false, -1, index, animate)


## A joined player: their portrait from the atlas.
func show_player(portrait_id: int, animate: bool = false) -> void:
	_change(true, portrait_id, _figure_index, animate)


## Another stranger under the loupe: the silhouette fades over, the card stays.
func swap_figure(index: int) -> void:
	if _known or figures.is_empty():
		return
	_kill()
	_tween = create_tween()
	_tween.tween_property(figure, "modulate:a", 0.0, fade_sec)
	_tween.tween_callback(func() -> void:
		_figure_index = index
		_show())
	_tween.tween_property(figure, "modulate:a", 1.0, fade_sec)


func _change(known: bool, portrait_id: int, index: int, animate: bool) -> void:
	if known == _known and portrait_id == _portrait_id and index == _figure_index and is_node_ready():
		return
	var apply := func() -> void:
		_known = known
		_portrait_id = portrait_id
		_figure_index = index
		_show()
	if not animate or not is_inside_tree():
		apply.call()
		return
	_kill()
	_tween = create_tween().set_trans(Tween.TRANS_SINE)
	_tween.tween_property(body, "scale:x", 0.0, flip_sec * 0.5).set_ease(Tween.EASE_IN)
	_tween.tween_callback(apply)
	_tween.tween_property(body, "scale:x", 1.0, flip_sec * 0.5).set_ease(Tween.EASE_OUT)


func _paint() -> void:
	paper.texture = gold_texture if gold else paper_texture
	figure.self_modulate = gold_figure_tint if gold else figure_tint
	glow.visible = gold


func _show() -> void:
	portrait.visible = _known
	figure.visible = not _known
	if _known:
		portrait.portrait_id = _portrait_id
	elif not figures.is_empty():
		figure.texture = figures[posmod(_figure_index, figures.size())]


func _kill() -> void:
	if _tween:
		_tween.kill()
	body.scale.x = 1.0
	figure.modulate.a = 1.0
