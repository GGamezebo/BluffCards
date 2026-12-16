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
	out._bend(longest, width, cfg)
	var half := out.turn * (longest - 1) * 0.5
	var one_row := _row_height(out.reach, half, cfg)
	if rows > 1:
		out.step = clampf((height - one_row) / (rows - 1), 0.0, cfg.row_step)
	out.box = Vector2(2.0 * out.reach * sin(half) + cfg.aspect * cos(half), one_row + out.step * (rows - 1))
	out.middle = out.reach - out.box.y * 0.5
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


## The arc of `count` cards as wide as `width`: its radius gives way first, then its opening.
func _bend(count: int, width: float, cfg: PacketFanConfig) -> void:
	reach = _free_reach(count, cfg)
	if count < 2:
		return
	var half := _spread(count, cfg) * 0.5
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
