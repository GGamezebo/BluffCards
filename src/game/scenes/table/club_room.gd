class_name ClubRoom
extends Control

## Room of the private club behind the table of 4 and 6 players (plan `club-table`), cut from the
## approved concept (`concept/style-studies/noir-club/club-table.webp`, `cut_club_plates.py`):
## - `room`: wood wall, the arched window on the night city, two amber sconces; on screens wider
##   than the room the side wall goes on in tiles (`side_left` / `side_right`);
## - `table`: the padded black leather rail with its brass trim and the emerald felt down to the
##   screen bottom; a 9-slice: the rail band keeps its shape, the felt below stretches.
## Both plates are drawn at one scale: the table passes the top middle of the rail (`apex`) and the
## scale of the seats (`k`, plate px → local px) in `apply`, so the seats stand on the rail as in
## the concept. Pure decor: every node ignores input; no UI, text, portraits or cards are baked in.

@export_group("Nodes")
@export var room: TextureRect
@export var side_left: TextureRect
@export var side_right: TextureRect
@export var table: NinePatchRect

@export_group("Plates")
## Width of both plates in plate px (`assets/art/noir/club/layout.json` `plate_width`).
@export var plate_width: float = 869.0
## Top middle of the rail in the room plate and in the table plate (plate px).
@export var rail_apex_in_room: float = 534.0
@export var rail_apex_in_table: float = 38.0
## The room may lose at most this share of its height above the rail off the top of the screen;
## beyond it the room shrinks and the side wall fills the sides.
@export_range(0.0, 0.5) var room_max_crop: float = 0.18


## Scale of the plates when the table spans the main column: the concept look on a phone.
func fit_scale(main_width: float) -> float:
	return main_width / plate_width


## `main` = the main column (between the side panels), `apex` = top middle of the rail, both
## global; `k` = plate px → local px, set by the seats. The table spans the main column (its width
## may stretch the plate sideways), the room stands on the rail line.
func apply(main: Rect2, apex: Vector2, k: float) -> void:
	var inv := get_global_transform().affine_inverse()
	var m := Rect2(inv * main.position, main.size)
	var a := inv * apex
	_place_table(m, a, k)
	_place_room(m, a, k)


func _place_table(m: Rect2, a: Vector2, k: float) -> void:
	var top := a.y - rail_apex_in_table * k
	table.position = Vector2(m.position.x, top)
	table.scale = Vector2(m.size.x / plate_width, k)
	table.size = Vector2(plate_width, maxf(float(table.patch_margin_top), (size.y - top) / k))


func _place_room(m: Rect2, a: Vector2, k: float) -> void:
	var s := k
	# Never a gap over the room; never more than `room_max_crop` of it cut off the top.
	if a.y - rail_apex_in_room * s > 0.0:
		s = a.y / rail_apex_in_room
	elif rail_apex_in_room * s - a.y > rail_apex_in_room * s * room_max_crop:
		s = a.y / (rail_apex_in_room * (1.0 - room_max_crop))
	var w := plate_width * s
	var x := m.get_center().x - w * 0.5
	var y := a.y - rail_apex_in_room * s
	room.position = Vector2(x, y)
	room.size = Vector2(plate_width, float(room.texture.get_height()))
	room.scale = Vector2.ONE * s
	_place_side(side_left, x, y, s, true)
	_place_side(side_right, x + w, y, s, false)


## The side wall goes on from the room's edge outward in tiles mirrored in turn (`texture_repeat`
## mirror); the tile at the edge faces the room's own edge columns (the left one is `flip_h`).
func _place_side(side: TextureRect, edge: float, y: float, s: float, left: bool) -> void:
	var tile := float(side.texture.get_width())
	var room_edge := edge if left else size.x - edge
	var count := maxi(0, ceili(room_edge / (tile * s)))
	side.visible = count > 0
	if count == 0:
		return
	side.size = Vector2(tile * count, float(side.texture.get_height()))
	side.scale = Vector2.ONE * s
	side.position = Vector2(edge - side.size.x * s if left else edge, y)
