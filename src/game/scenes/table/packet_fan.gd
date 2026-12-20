class_name PacketFan
extends RefCounted

## Geometry of the last packet on the cloth: cards of one size on an arc. The number of cards changes
## only the arrangement — they close up, then open into a second and a third row (the same arc, lower
## on the cloth), then spread beyond their column (`PacketFanConfig`) — never the size of a card.
## Pure math: every length is in card heights.

## Rows from the back one: how many cards each holds and how far below the back row it lies.
var counts: Array[int] = []
var step: float = 0.0
## Pivot of the arc to the top of a card, and the turn between neighbours (radians).
var reach: float = 0.0
var turn: float = 0.0
## The box around the fan and its centre over the pivot of the back row.
var box := Vector2.ZERO
var middle: float = 0.0
## Share of its size the rank label of a claim card keeps (1 = whole): a dense, low fan shrinks it so
## the last card of every back row shows it under the row in front.
var index_fit: float = 1.0


## Fan of `count` cards. `column` = the width it keeps to while it can, `board` = the width it never
## leaves, `height` = the height it has.
static func fit(count: int, column: float, board: float, height: float, cfg: PacketFanConfig) -> PacketFan:
	var out := PacketFan.new()
	var n := maxi(count, 1)
	var widest := maxf(column, natural_width(cfg.column_cards, cfg))
	var rows := 1
	var most := clampi(1 + floori((height - cfg.arc_room) / cfg.row_step_min), 1, cfg.max_rows)
	while rows < most and _needed(_in_row(n, rows), cfg) > widest:
		rows += 1
	var longest := _in_row(n, rows)
	for row in rows:
		out.counts.append(floori(float(n + rows - 1 - row) / rows))
	var width := minf(minf(natural_width(longest, cfg), maxf(widest, _needed(longest, cfg))), maxf(board, cfg.aspect))
	out._lay(rows, longest, width, height, 1.0, cfg)
	if rows > 1 and out.step < cfg.index_band:
		out._flatten(rows, longest, width, height, cfg)
	if rows > 1 and out.step < cfg.index_band:
		out.index_fit = out._fit_index(rows, cfg)
	return out


## Width of one row of `count` cards lying free.
static func natural_width(count: int, cfg: PacketFanConfig) -> float:
	var half := _spread(count, cfg) * 0.5
	return 2.0 * _free_reach(count, cfg) * sin(half) + cfg.aspect * cos(half)


## Height of one row of `count` cards lying free.
static func natural_height(count: int, cfg: PacketFanConfig) -> float:
	return _row_height(_free_reach(count, cfg), _spread(count, cfg) * 0.5, cfg)


## Turn of card `index` of a row of `count` (a shorter row keeps the turn between its cards).
func angle(index: int, count: int) -> float:
	return turn * (index - (count - 1) * 0.5)


## Shape of the fan for a row of `longest` cards `width` wide in `height`; `flat` shares the free
## opening of the arc (1 = as designed).
func _lay(rows: int, longest: int, width: float, height: float, flat: float, cfg: PacketFanConfig) -> void:
	_bend(longest, width, flat, cfg)
	var half := turn * (longest - 1) * 0.5
	var one_row := _row_height(reach, half, cfg)
	step = 0.0
	if rows > 1:
		step = clampf((height - one_row) / (rows - 1), 0.0, cfg.row_step)
	box = Vector2(2.0 * reach * sin(half) + cfg.aspect * cos(half), one_row + step * (rows - 1))
	middle = reach - box.y * 0.5


## A low board: the rows lie too close to show the rank corner of the cards behind. The arc flattens
## only as much as it takes to open `PacketFanConfig.index_band` of every back row (its width and the
## height it fills stay), or as far as `flat_min` lets it when the board has no more room.
func _flatten(rows: int, longest: int, width: float, height: float, cfg: PacketFanConfig) -> void:
	var flattest := cfg.flat_min
	var free := 1.0
	_lay(rows, longest, width, height, flattest, cfg)
	if step < cfg.index_band:
		return
	for _i in 14:
		var mid := (flattest + free) * 0.5
		_lay(rows, longest, width, height, mid, cfg)
		if step >= cfg.index_band:
			flattest = mid
		else:
			free = mid
	_lay(rows, longest, width, height, flattest, cfg)


## Share the rank glyph shrinks to so the last card of each back row shows it whole: how far below the
## top of that card the first card of a later row (drawn over it) reaches, found by probing.
func _fit_index(rows: int, cfg: PacketFanConfig) -> float:
	var room := cfg.index_glyph + cfg.index_gap
	var pivot := Vector2(cfg.aspect * 0.5, reach)
	for row in rows - 1:
		var last := counts[row] - 1
		var turned := angle(last, counts[row])
		for s in cfg.index_samples:
			var u := lerpf(cfg.index_left, cfg.index_right, float(s) / (cfg.index_samples - 1))
			var v := 0.0
			while v < room:
				var at := Vector2(0.0, row * step) + (Vector2(u, v) - pivot).rotated(turned)
				if _covered(at, row + 1, rows, pivot, cfg):
					room = v
					break
				v += cfg.index_probe
	return clampf((room - cfg.index_gap) / cfg.index_glyph, cfg.index_min, 1.0)


## Whether a card of rows `from` .. `rows - 1` lies over the point `at` (card heights, fan space).
func _covered(at: Vector2, from: int, rows: int, pivot: Vector2, cfg: PacketFanConfig) -> bool:
	for row in range(from, rows):
		for j in counts[row]:
			var local := (at - Vector2(0.0, row * step)).rotated(-angle(j, counts[row])) + pivot
			if local.x >= 0.0 and local.x <= cfg.aspect and local.y >= 0.0 and local.y <= 1.0:
				return true
	return false


## The arc of `count` cards as wide as `width`: its radius gives way first, then its opening.
func _bend(count: int, width: float, flat: float, cfg: PacketFanConfig) -> void:
	reach = _free_reach(count, cfg)
	if count < 2:
		return
	var half := _spread(count, cfg) * 0.5 * flat
	reach = (width - cfg.aspect * cos(half)) / (2.0 * sin(half))
	if reach < cfg.reach_min:
		reach = cfg.reach_min
		var chord := Vector2(2.0 * reach, cfg.aspect)
		half = asin(clampf(width / chord.length(), 0.0, 1.0)) - chord.angle()
	turn = 2.0 * half / (count - 1)


## From the top of the middle card down to the lowest corner: its own or an outer card's.
static func _row_height(radius: float, half: float, cfg: PacketFanConfig) -> float:
	return radius - minf(radius - 1.0, (radius - 1.0) * cos(half) - cfg.aspect * 0.5 * sin(half))


static func _in_row(count: int, rows: int) -> int:
	return ceili(float(count) / rows)


## Width a row needs to leave every card a comfortable strip to tap.
static func _needed(count: int, cfg: PacketFanConfig) -> float:
	return cfg.aspect + (count - 1) * cfg.tap_strip


static func _spread(count: int, cfg: PacketFanConfig) -> float:
	if count < 2:
		return 0.0
	# Short packets tilt more around a closer pivot so the question marks stay visible.
	var open := cfg.short_turn_deg * (count - 1) if count <= cfg.short_cards else cfg.open_deg + cfg.open_step_deg * (count - 1)
	return deg_to_rad(minf(open, cfg.max_spread_deg))


static func _free_reach(count: int, cfg: PacketFanConfig) -> float:
	return cfg.short_reach if count <= cfg.short_cards else cfg.long_reach
