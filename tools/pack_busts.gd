extends SceneTree

## -- [--columns=N] <transparent sheet> <avatar IDs from left to right...>
func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	var columns := args.size() - 1
	if not args.is_empty() and args[0].begins_with("--columns="):
		columns = int(args[0].trim_prefix("--columns="))
		args.remove_at(0)
	if args.size() < 2 or columns < 1 or (args.size() - 1) % columns != 0:
		quit(1)
		return
	var sheet := Image.load_from_file(args[0])
	if not sheet or not sheet.detect_alpha():
		push_error("Expected a transparent portrait sheet")
		quit(1)
		return
	var dir := "res://assets/art/noir/busts/"
	DirAccess.make_dir_recursive_absolute(dir)
	var step := float(sheet.get_width()) / columns
	var height := float(sheet.get_height()) * columns / (args.size() - 1)
	for i in range(1, args.size()):
		if not args[i].is_valid_int() or int(args[i]) < 0:
			quit(1)
			return
		var col := (i - 1) % columns
		var row := floori(float(i - 1) / columns)
		var left := roundi(col * step)
		var width := roundi((col + 1) * step) - left
		var top := _gap(sheet, left, width, roundi(row * height))
		var bottom := _gap(sheet, left, width, roundi((row + 1) * height))
		var face := sheet.get_region(Rect2i(left, top, width, bottom - top))
		if face.get_used_rect().get_area() < face.get_size().x * face.get_size().y / 4.0:
			push_error("Missing portrait at " + args[i])
			quit(1)
			return
		face.fix_alpha_edges()
		face.resize(roundi(step * 480 / height), 480, Image.INTERPOLATE_LANCZOS)
		var path := dir + str(int(args[i])) + ".webp"
		if face.save_webp(path, true, 0.82) != OK:
			quit(1)
			return
		print(path, " ", FileAccess.get_file_as_bytes(path).size(), " bytes")
	quit()


## Generated rows may drift. Center the cut in a transparent gutter near the grid line.
func _gap(sheet: Image, x: int, width: int, y: int) -> int:
	if y == 0 or y == sheet.get_height():
		return y
	var best := y
	var longest := 0
	var run := 0
	for line in range(maxi(0, y - 64), mini(sheet.get_height(), y + 64)):
		run += 1
		for col in range(x, x + width):
			if sheet.get_pixel(col, line).a > 0.25:
				run = 0
				break
		if run > longest:
			longest = run
			best = line - floori(run * 0.5)
	return best
