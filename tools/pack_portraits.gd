extends SceneTree

## Center X, top and width of the head crop in units of 1/60 of the source width.
## Rows of ten follow avatar IDs. The bottom quarter also supplies the framed cards.
const CROPS := [
	[30,-3,57],[30,-3,53],[31,3,54],[31,1,50],[30,0,54],[31,-1,55],[30,-1,55],[31,0,51],[31,0,50],[31,-1,55],
	[30,0,54],[31,3,48],[30,0,52],[32,-2,55],[30,0,52],[30,-1,55],[30,0,52],[31,0,50],[30,-1,56],[30,4,54],
	[30,0,54],[30,0,54],[30,0,56],[31,2,51],[31,0,50],[30,-1,52],[30,2,58],[30,-1,55],[30,0,54],[31,0,51],
	[30,0,53],[30,-1,54],[31,0,50],[30,1,57],[30,-1,56],[30,2,52],[30,0,56],[30,-1,57],[31,0,50],[30,-1,55],
	[30,0,54],[30,0,51],[30,-1,52],[31,0,51],[32,-1,54],[30,0,52],[32,2,55],[30,0,51],[31,1,56],[30,0,52],
	[30,2,54],[30,0,50],[30,0,53],[31,1,52],[30,1,57],[30,-1,53],[30,0,50],[30,-2,55],[31,-1,53],[30,-2,55],
	[30,-2,55],[30,-1,52],[31,2,56],[30,-1,53],[31,-1,53],[30,0,52],[31,-3,55],[30,-1,53],[30,-1,51],[30,-2,54],
	[30,-2,55],[30,0,51],
]


func _initialize() -> void:
	var atlas := Image.create(2304, 1440, false, Image.FORMAT_RGBA8)
	for id in CROPS.size():
		var path := "res://assets/art/noir/busts/%d.webp" % id
		if id < 2:
			path = "res://assets/art/noir/profile/%s.png" % ["fedora", "masha"][id]
		var source := Image.load_from_file(ProjectSettings.globalize_path(path))
		if source == null:
			quit(1)
			return
		source.convert(Image.FORMAT_RGBA8)
		var unit := source.get_width() / 60.0
		var crop: Array = CROPS[id]
		var side := roundi(crop[2] * unit)
		var left := roundi(crop[0] * unit - side * 0.5)
		var top := roundi(crop[1] * unit)
		var cell := source.get_region(Rect2i(left, top, side, roundi(side * 1.25)))
		cell.fix_alpha_edges()
		cell.resize(192, 240, Image.INTERPOLATE_LANCZOS)
		var pos := Vector2i(id % 12, floori(id / 12.0)) * Vector2i(192, 240)
		atlas.blit_rect(cell, Rect2i(Vector2i.ZERO, cell.get_size()), pos)
	quit(atlas.save_webp("res://assets/art/portraits/noir_portraits.webp", true, 0.92))
