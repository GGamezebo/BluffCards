class_name HandFan
extends RefCounted

## Geometry of the hand: ranks side by side on an arc, cards of one rank stacked towards its centre.
## A short hand is an open fan; more ranks and deeper stacks straighten it until the columns stand
## almost upright (`HandFanConfig`). Pure math: plain sizes in, poses out.

## Layout passes: the arc's overhang depends on the card height it limits.
const PASSES := 8

var card_size := Vector2.ZERO
## Distance between the centres of neighbouring columns.
var pitch: float = 0.0
## Distance between cards of one rank, along the column.
var step: float = 0.0
## Opening of the whole fan, radians.
var spread: float = 0.0
## How far a chosen card rises.
var lift: float = 0.0
## Face layout: strip of the index, rank font, small suit, big pip.
var index_width: float = 0.0
var rank_font: int = 0
var suit_size: float = 0.0
var pip_size: float = 0.0
var pip_center := Vector2.ZERO

var _columns: int = 1
var _rows: int = 1
var _radius: float = 0.0
## Top middle column's centre in the area.
var _origin := Vector2.ZERO


## Fan of `columns` ranks, at most `rows` cards deep, fitted into `area`.
static func fit(columns: int, rows: int, area: Vector2, cfg: HandFanConfig) -> HandFan:
	var out := HandFan.new()
	out._columns = maxi(columns, 1)
	out._rows = maxi(rows, 1)
	out.spread = out._opening(cfg)
	var height := cfg.max_height
	if columns > cfg.bend_from:
		# A straighter arc leaves room for taller cards, but one more rank must never enlarge them.
		height = fit(columns - 1, rows, area, cfg).card_size.y
	var front := _by_row(cfg.front_visible, out._rows)
	var box := Rect2()
	for i in PASSES:
		out._size_to(height, area.x, cfg)
		box = out._bounds(front)
		if box.size.y <= area.y and box.size.x <= area.x + 0.5:
			break
		height *= minf(area.y / box.size.y, area.x / box.size.x)
	out._origin = Vector2(area.x * 0.5, (area.y - box.size.y) * 0.5 - box.position.y)
	out._lay_face(cfg)
	return out


## Centre of a card and its tilt: `column` left to right, `row` 0 = the back card of its rank.
func center(column: int, row: int) -> Vector2:
	var a := angle(column)
	return _origin + _on_arc(a) + Vector2(-sin(a), cos(a)) * row * step


func angle(column: int) -> float:
	return 0.0 if _columns < 2 else spread * (float(column) / (_columns - 1) - 0.5)


func _opening(cfg: HandFanConfig) -> float:
	var open := minf(cfg.tilt_step_deg * (_columns - 1), cfg.tilt_max_deg)
	var crowd := clampf(float(_columns - cfg.bend_from) / maxf(1.0, cfg.bend_to - cfg.bend_from), 0.0, 1.0)
	return deg_to_rad(open * lerpf(1.0, cfg.bend_min, crowd) * _by_row(cfg.bend_by_rows, _rows))


func _size_to(height: float, width: float, cfg: HandFanConfig) -> void:
	card_size = Vector2(height * cfg.aspect, height)
	step = height * cfg.row_step
	lift = height * cfg.lift if _rows == 1 else minf(height * cfg.lift, step * cfg.lift_row_max)
	pitch = 0.0
	_radius = 0.0
	if _columns < 2:
		return
	# The outer cards lean out: their corners take this much beyond the outer centres.
	var overhang := card_size.x * cos(spread * 0.5) + card_size.y * sin(spread * 0.5)
	pitch = clampf((width - overhang) / (_columns - 1), 1.0, card_size.x * cfg.max_pitch)
	var half := pitch * (_columns - 1) * 0.5
	_radius = half / sin(spread * 0.5) if spread > 0.001 else 0.0


## The index keeps to the strip a neighbour leaves open and, in a stack, above the next row. The pip
## stays in that strip too once the columns stand close.
func _lay_face(cfg: HandFanConfig) -> void:
	var open := card_size.x if _columns < 2 else minf(pitch, card_size.x)
	index_width = minf(card_size.x * cfg.index_width, open)
	var by_height := step * cfg.rank_share_row if _rows > 1 else card_size.y * cfg.rank_share
	rank_font = maxi(8, floori(minf(by_height, index_width * 0.92)))
	suit_size = rank_font * cfg.suit_share
	pip_size = minf(card_size.x * cfg.pip_share, open * 0.8)
	pip_center = Vector2(minf(card_size.x * cfg.pip_at.x, maxf(open * 0.5, index_width * 0.5)), card_size.y * cfg.pip_at.y)


## Point of the arc for a tilt; the fan's middle is at zero. A straight hand has no radius.
func _on_arc(a: float) -> Vector2:
	if _radius <= 0.0:
		return Vector2(0.0 if spread <= 0.0 else a / spread * pitch * (_columns - 1), 0.0)
	return Vector2(_radius * sin(a), _radius * (1.0 - cos(a)))


## Box around the whole fan with its front cards cut at `front` of their height.
func _bounds(front: float) -> Rect2:
	var box := Rect2()
	for column in _columns:
		var a := angle(column)
		var at := _on_arc(a)
		var side := Vector2(cos(a), sin(a)) * card_size.x * 0.5
		var down := Vector2(-sin(a), cos(a))
		var top := at - down * card_size.y * 0.5
		var bottom := at + down * (card_size.y * (front - 0.5) + step * (_rows - 1))
		if column == 0:
			box = Rect2(top, Vector2.ZERO)
		for point: Vector2 in [top - side, top + side, bottom - side, bottom + side]:
			box = box.expand(point)
	return box


static func _by_row(values: PackedFloat32Array, rows: int) -> float:
	return 1.0 if values.is_empty() else values[clampi(rows - 1, 0, values.size() - 1)]
