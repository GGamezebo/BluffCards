class_name ClubRoom
extends Control

## Minimal club table behind the tables of 4 and 6 players (plan `club-table`, `06-minimal-table.md`;
## phone mocks `concept/style-studies/noir-club/minimal-table-4p.webp` and `-6p.png`, the arc of
## the 4-player one for both; light and colours from the left half of `minimal-table.webp`, numbers in
## `assets/art/noir/club/minimal_table.json` by `measure_minimal_table.py`):
## - `backdrop_glow` over the night: a soft lighter teal behind the opponents;
## - `felt`: the muted teal cloth under the rail down to the screen bottom; its children (shade to
##   the bottom, light behind the fan, light pool under the rail centre) are clipped to it;
## - `rail`: one smooth dark brown arc with a thin bronze top edge (the profile across it is the
##   texture), `rail_shadow` under it on the felt, `rail_glint` a short warm glint in the middle.
## A paid tournament is a hall of its own: `dress` tints the cloth and, calmer, the air behind the
## players (`night`, `backdrop_glow`); the rail with its shadow and glint keeps its bronze.
## The rail top follows y = apex + depth · |t| ^ power, t = -1 .. 1 across the main column (it goes
## on outside it, behind the side panels). Lengths are in mock px (the phone mock is `design_width`
## wide, `ClubLayout` uses the same unit) × the seats' scale `k`. Pure decor: no input, UI, text or cards.

@export_group("Nodes")
@export var night: Control
@export var backdrop_glow: Control
@export var felt: Polygon2D
@export var felt_shade: Control
@export var felt_light: Control
@export var felt_pool: Control
@export var rail: Line2D
@export var rail_shadow: Line2D
@export var rail_glint: Line2D

@export_group("Rail")
## Width of the phone mock in mock px: the unit of all lengths here and in `ClubLayout`.
@export var design_width: float = 640.0
## How far the rail runs down from its top middle to the main column's edges (mock: 80 of 640).
@export var rail_depth: float = 80.0
## Shape of the arc as on the mock; landscape makes it flatter (down to `rail_power_min`) when the
## seats need it.
@export_range(1.0, 4.0) var rail_power: float = 2.6
@export_range(1.0, 4.0) var rail_power_min: float = 1.6
## Landscape: gap between the bottom of the middle plate and the rail top (mock: 24).
@export var rail_gap: float = 24.0
## Landscape: least gap between any plate corner and the rail top.
@export var rail_clear: float = 9.0
## Thickness of the rail (bronze edge, brown body, dark lower lip) and of its shadow on the felt.
@export var rail_thickness: float = 25.0
@export var rail_shadow_width: float = 22.0
## Half length of the glint along the middle of the rail.
@export var glint_half: float = 88.0
## Points along the arc.
@export_range(8, 256) var samples: int = 96

@export_group("Light")
## Backdrop glow: its centre above the rail apex and its size (× main column width, × design px).
@export var backdrop_glow_rise: float = 205.0
@export var backdrop_glow_width: float = 1.4
@export var backdrop_glow_height: float = 736.0
## Light behind the fan: its centre below the rail apex and its size.
@export var felt_light_drop: float = 220.0
@export var felt_light_width: float = 1.2
@export var felt_light_height: float = 560.0
## Pool of light right under the rail centre: its size.
@export var felt_pool_width: float = 0.75
@export var felt_pool_height: float = 270.0

@export_group("")
## Colours of the paid tournaments.
@export var halls: HallPalette

const _POWER_STEP := 0.05

var _own_felt: Color
var _hall := -1
var _cloth := Color.TRANSPARENT


func _ready() -> void:
	_own_felt = felt.color
	halls.changed.connect(func() -> void: dress(_hall, _cloth))


## Dresses the room from scratch, so nothing of the previous hall stays: `hall` = the paid tournament
## in ascending fee order (-1 = the room's own teal), `cloth` = the player's own cloth (transparent =
## none). An own cloth wins over the hall: the whole room keeps its own light with it.
func dress(hall: int, cloth := Color.TRANSPARENT) -> void:
	_hall = hall
	_cloth = cloth
	var own := cloth.a > 0.0
	var paid := not own and hall >= 0 and hall < mini(halls.cloths.size(), halls.airs.size())
	felt.color = cloth if own else _own_felt
	felt.modulate = halls.cloths[hall] if paid else Color.WHITE
	var air := halls.airs[hall] if paid else Color.WHITE
	night.modulate = air
	backdrop_glow.modulate = air


## Seat scale when the seats span the main column: the mock look on a phone.
func fit_scale(main_width: float) -> float:
	return main_width / design_width


## Rail for seats along it. `corners` = bottom corners of the plates in design px: x from the middle
## of the main column, y down from the bottom of the middle plate; `half` = half the main column in
## design px. Returns (rail top below the middle plate, power of the arc): the sketch arc, made
## flatter or lower only as far as every plate keeps `rail_clear` above the rail.
func fit_rail(corners: PackedVector2Array, half: float) -> Vector2:
	var best := Vector2(INF, rail_power)
	var power := rail_power
	while power >= rail_power_min - 0.001:
		var gap := rail_gap
		for c in corners:
			gap = maxf(gap, c.y + rail_clear - rail_depth * pow(absf(c.x) / half, power))
		if gap < best.x - 0.01:
			best = Vector2(gap, power)
		if gap <= rail_gap + 0.01:
			break
		power -= _POWER_STEP
	return best


## Lowest point of the rail band below its top (design px): the cloth starts below it.
func rail_reach() -> float:
	return rail_thickness


## Lower edge of the rail band (not its shadow) at global `x`: global y.
func rail_bottom_at(x: float) -> float:
	var xform := rail.get_global_transform()
	var under := Vector2(0.0, rail.width * 0.5)
	var prev := Vector2(-INF, -INF)
	for point in rail.points:
		var p := xform * (point + under)
		if p.x >= x:
			return p.y if prev.x == -INF else lerpf(prev.y, p.y, inverse_lerp(prev.x, p.x, x))
		prev = p
	return prev.y


## `main` = the main column (between the side panels), `apex` = top middle of the rail, both global;
## `k` = design px → local px, set by the seats; `power` from `fit_rail`.
func apply(main: Rect2, apex: Vector2, k: float, power: float) -> void:
	var inv := get_global_transform().affine_inverse()
	var m := Rect2(inv * main.position, main.size)
	var a := inv * apex
	var half := m.size.x * 0.5
	var depth := rail_depth * k
	var top := PackedVector2Array()
	var margin := rail_thickness * k
	for i in samples + 1:
		var x := lerpf(-margin, size.x + margin, float(i) / samples)
		var y := a.y + depth * pow(absf(x - a.x) / half, power)
		top.append(Vector2(x, minf(y, size.y + margin)))
	_place_rail(top, k)
	_place_felt(top, m, a, k)
	backdrop_glow.size = Vector2(m.size.x * backdrop_glow_width, backdrop_glow_height * k)
	backdrop_glow.position = Vector2(a.x, a.y - backdrop_glow_rise * k) - backdrop_glow.size * 0.5


func _place_rail(top: PackedVector2Array, k: float) -> void:
	rail.width = rail_thickness * k
	rail.points = _shifted(top, rail.width * 0.5)
	rail_shadow.width = rail_shadow_width * k
	rail_shadow.points = _shifted(top, rail.width + rail_shadow.width * 0.5)
	var glint := PackedVector2Array()
	var middle := (top[0].x + top[top.size() - 1].x) * 0.5
	for p in rail.points:
		if absf(p.x - middle) <= glint_half * k:
			glint.append(p)
	rail_glint.width = rail.width
	rail_glint.points = glint


func _place_felt(top: PackedVector2Array, m: Rect2, a: Vector2, k: float) -> void:
	var outline := _shifted(top, rail_thickness * k * 0.5)
	outline.append(Vector2(outline[outline.size() - 1].x, size.y))
	outline.append(Vector2(outline[0].x, size.y))
	felt.polygon = outline
	felt_shade.position = Vector2(0.0, a.y)
	felt_shade.size = Vector2(size.x, maxf(1.0, size.y - a.y))
	felt_light.size = Vector2(m.size.x * felt_light_width, felt_light_height * k)
	felt_light.position = Vector2(a.x, a.y + felt_light_drop * k) - felt_light.size * 0.5
	felt_pool.size = Vector2(m.size.x * felt_pool_width, felt_pool_height * k)
	felt_pool.position = Vector2(a.x - felt_pool.size.x * 0.5, a.y + rail_thickness * k - felt_pool.size.y * 0.5)


func _shifted(points: PackedVector2Array, dy: float) -> PackedVector2Array:
	var out := PackedVector2Array()
	for p in points:
		out.append(p + Vector2(0.0, dy))
	return out
