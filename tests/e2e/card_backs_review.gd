extends SceneTree

## Offline review of the card backs of the deck, each forced in
## turn (the game itself keeps its random pick):
## godot --path . --script res://tests/e2e/card_backs_review.gd [-- --only=classic_green --slow=3]
## Opens a window (needs a GPU, the Compatibility renderer as in the game). No server or account.
## Writes build/card-backs-review/:
## - `table-<back>-<w>x<h>.png` the demo table at phone and PC size (actual size, project stretch);
## - `sheet-<back>.png` the texture on white / black / teal, at 24, 48, 72, 120 and 200 px wide
##   through the game's filter (linear + mipmaps), and its corners / edge enlarged texel by texel;
## - `motion-<back>/table-<step>-NNN.png` the demo table's own move (packet flies in turning crosswise,
##   claim cards turn over into backs onto the pile) and an opponent's move off its stack, frame by frame;
## - `motion-<back>/bench-NNN.png` real flying cards (flying_card.tscn under a Motion-like layer) at
##   three sizes on the cloth, moving, turning, zooming and turning over (back ↔ face);
## - `report.txt` per back: every visible back on the table and in every recorded frame is the forced
##   one (`foreign_back_frames` must be 0), and a shimmer measure of a seat-stack-sized card gliding,
##   turning and zooming slowly: mean per-pixel change between neighbouring frames relative to the
##   card's contrast, with the game's filter (mipmaps) and, for comparison, plain linear filtering.

const OUT := "res://build/card-backs-review"
const DECK := preload("res://src/game/scenes/table/deck_backs.tres")
const OLD_BACK := preload("res://assets/art/noir/card_back.svg")
## Backs reviewed besides the deck's (none now; a back taken out of the deck can stay reviewed here).
const EXTRA: Array[Texture2D] = []
const TABLE_SIZES: Array[Vector2i] = [Vector2i(390, 844), Vector2i(1280, 800)]
const THUMBS: Array[int] = [24, 48, 72, 120, 200]
const BACKGROUNDS: Array[Color] = [Color.WHITE, Color.BLACK, Color(0.11, 0.294, 0.294)]
const CLOTH := Color(0.11, 0.294, 0.294)
## Height of one background band of the sheet.
const BAND := 420
const BENCH_SIZE := Vector2i(960, 600)
const BENCH_FRAMES := 150

var _report: Array[String] = []
var _forced: Texture2D
var _foreign_frames: int = 0
var _checked_frames: int = 0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var only := ""
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--only="):
			only = arg.trim_prefix("--only=")
		elif arg.begins_with("--slow="):
			Engine.time_scale = 1.0 / maxf(1.0, float(arg.trim_prefix("--slow=")))
	if Engine.time_scale == 1.0:
		Engine.time_scale = 1.0 / 3.0
	DirAccess.make_dir_recursive_absolute(OUT)
	_report.append("card backs review  renderer=%s  time_scale=%.3f" % [
		ProjectSettings.get_setting("rendering/renderer/rendering_method"), Engine.time_scale])
	for texture in _all_backs():
		var back_name := texture.resource_path.get_file().get_basename()
		if not only.is_empty() and back_name != only:
			continue
		_forced = texture
		_foreign_frames = 0
		_checked_frames = 0
		var motion_dir := OUT.path_join("motion-" + back_name)
		DirAccess.make_dir_recursive_absolute(motion_dir)
		for file in DirAccess.get_files_at(motion_dir):
			DirAccess.remove_absolute(motion_dir.path_join(file))
		_report.append("")
		_report.append("[%s] %s  %dx%d%s" % [back_name, _forced.resource_path, _forced.get_width(), _forced.get_height(),
			"" if DECK.backs.has(_forced) else "  (not in the deck)"])
		for dimensions in TABLE_SIZES:
			await _table_shot(back_name, dimensions)
		await _sheet(back_name)
		await _table_motion(motion_dir)
		await _bench(motion_dir)
		_report.append("  foreign_back_frames=%d of %d checked frames" % [_foreign_frames, _checked_frames])
	if only.is_empty() or only == "outline":
		await _outline()
	var file := FileAccess.open(OUT.path_join("report.txt"), FileAccess.WRITE)
	file.store_string("\n".join(_report) + "\n")
	file.close()
	print("\n".join(_report))
	print("review: %s" % ProjectSettings.globalize_path(OUT))
	quit()


## The table with only the forced back in its deck set: the table still "picks" — from one.
func _open_table(dimensions: Vector2i) -> Node:
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_CANVAS_ITEMS
	root.size = dimensions
	var forced := DeckBacks.new()
	forced.backs = [_forced]
	var scene: Node = load("res://src/game/scenes/table/table.tscn").instantiate()
	scene.set("deck_backs", forced)
	root.add_child(scene)
	scene.initialize(scene._default_data())
	await create_timer(0.8, true, false, true).timeout
	return scene


func _close_table(scene: Node) -> void:
	scene.deinit()
	scene.queue_free()
	await process_frame


func _table_shot(back_name: String, dimensions: Vector2i) -> void:
	var scene := await _open_table(dimensions)
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(OUT.path_join("table-%s-%dx%d.png" % [back_name, dimensions.x, dimensions.y]))
	var backs := _visible_backs(scene)
	var foreign := backs.filter(func(rect: TextureRect) -> bool: return rect.texture != _forced)
	_report.append("  table %dx%d: visible backs=%d foreign=%d" % [dimensions.x, dimensions.y, backs.size(), foreign.size()])
	await _close_table(scene)


func _all_backs() -> Array[Texture2D]:
	var all: Array[Texture2D] = DECK.backs.duplicate()
	all.append_array(EXTRA)
	return all


## Every visible TextureRect that shows a card back (any back of the set, the old navy one).
func _visible_backs(node: Node) -> Array:
	var found: Array = []
	for child in node.find_children("*", "TextureRect", true, false):
		var rect := child as TextureRect
		if rect.is_visible_in_tree() and rect.modulate.a > 0.0 and (rect.texture == OLD_BACK or _all_backs().has(rect.texture)):
			found.append(rect)
	return found


func _check_frame(scene: Node) -> String:
	var backs := _visible_backs(scene)
	var foreign := 0
	for rect in backs:
		if (rect as TextureRect).texture != _forced:
			foreign += 1
	_checked_frames += 1
	if foreign > 0:
		_foreign_frames += 1
	return "backs=%d foreign=%d" % [backs.size(), foreign]


## The demo table's own move and an opponent's (as tests/e2e/table_motion_frames.gd), at PC size.
func _table_motion(motion_dir: String) -> void:
	var scene := await _open_table(Vector2i(1280, 800))
	var view: Dictionary = scene.demo_view.data.duplicate(true)
	var mine: Dictionary = view.duplicate(true)
	mine["hand"] = [34, 38, 43, 48]
	mine["seats"][0]["cards"] = 4
	mine["deal"]["last"] = 0
	mine["deal"]["actor"] = 1
	mine["deal"]["pile"] = 14
	mine["deal"]["packets"] = [5, 3, 3, 3]
	var lines: Array[String] = []
	await _record(scene, motion_dir, "mine", mine, [{"t": "play", "seat": 0, "count": 3, "cards": [8, 17, 27], "rank": 11},
		{"t": "turn", "seat": 0, "to": 1}], lines)
	var theirs: Dictionary = mine.duplicate(true)
	theirs["seats"][1]["cards"] = 3
	theirs["deal"]["last"] = 1
	theirs["deal"]["actor"] = 2
	theirs["deal"]["pile"] = 16
	theirs["deal"]["packet"] = 2
	theirs["deal"]["packets"] = [5, 3, 3, 3, 2]
	await _record(scene, motion_dir, "theirs", theirs, [{"t": "play", "seat": 1, "count": 2, "rank": 11},
		{"t": "turn", "seat": 1, "to": 2}], lines)
	var file := FileAccess.open(motion_dir.path_join("table-frames.log"), FileAccess.WRITE)
	file.store_string("\n".join(lines) + "\n")
	file.close()
	await _close_table(scene)


func _record(scene: Node, motion_dir: String, step: String, view: Dictionary, events: Array, lines: Array[String]) -> void:
	scene.match_events.ev_view.emit(view, events)
	var frame := 0
	var calm := 0
	while calm < 12 and frame < 400:
		await RenderingServer.frame_post_draw
		lines.append("%s %03d busy=%s %s" % [step, frame, scene.get("_busy"), _check_frame(scene)])
		root.get_texture().get_image().save_png(motion_dir.path_join("table-%s-%03d.png" % [step, frame]))
		calm = 0 if scene.get("_busy") else calm + 1
		frame += 1
	_report.append("  table motion %s: %d frames" % [step, frame])


## The texture through the game's filter at small sizes, and its edge texel by texel.
func _sheet(back_name: String) -> void:
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
	root.size = Vector2i(1240, 3 * BAND)
	var sheet := Control.new()
	sheet.size = Vector2(root.size)
	root.add_child(sheet)
	var texture := _forced
	for band in BACKGROUNDS.size():
		var bg := ColorRect.new()
		bg.color = BACKGROUNDS[band]
		bg.position = Vector2(0, band * BAND)
		bg.size = Vector2(root.size.x, BAND)
		sheet.add_child(bg)
		var x := 16.0
		for width in THUMBS:
			var height := width * float(texture.get_height()) / texture.get_width()
			var thumb := _rect(texture, CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS)
			thumb.position = Vector2(x, 16)
			thumb.size = Vector2(width, height)
			bg.add_child(thumb)
			# The same width turned like a card in a stack / in the air (small sizes, under the upright one).
			if width > 120:
				x += width + 18.0
				continue
			var turned := _rect(texture, CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS)
			turned.size = Vector2(width, height)
			turned.pivot_offset = turned.size * 0.5
			turned.rotation = 0.18
			turned.position = Vector2(x, 32 + height)
			bg.add_child(turned)
			x += width + 18.0
		# Corners and a straight edge, texel by texel (nearest, x3).
		var zooms := [Rect2(0, 0, 72, 72), Rect2(texture.get_width() - 72, texture.get_height() - 72, 72, 72),
			Rect2(texture.get_width() - 40, texture.get_height() * 0.5 - 36, 40, 72)]
		for zoom in zooms:
			var atlas := AtlasTexture.new()
			atlas.atlas = texture
			atlas.region = zoom
			var big := _rect(atlas, CanvasItem.TEXTURE_FILTER_NEAREST)
			big.position = Vector2(x, 16)
			big.size = (zoom as Rect2).size * 3.0
			bg.add_child(big)
			x += big.size.x + 12.0
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(OUT.path_join("sheet-%s.png" % back_name))
	sheet.queue_free()
	await process_frame


## Outer outline of the face card and of every back at the same sizes and position, shadows off, on
## the cloth: bounding box, centre and corner inset (how far the rounded corner cuts in along the
## diagonal) of the drawn card, measured from the screenshot. Also the flying card's shadow rect.
func _outline() -> void:
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
	var sizes: Array[Vector2] = [Vector2(84, 120), Vector2(124, 174), Vector2(146, 206)]
	root.size = Vector2i(1240, 260 * sizes.size())
	_report.append("")
	_report.append("[outline] face vs backs, same size and position, shadows off (px of the screenshot)")
	var row := 0
	var strip := Image.create(root.size.x, root.size.y, false, Image.FORMAT_RGBA8)
	for card_size in sizes:
		var kinds: Array = [["face", null]]
		for texture in _all_backs():
			kinds.append([texture.resource_path.get_file().get_basename(), texture])
		var x := 20
		for kind in kinds:
			var bg := ColorRect.new()
			bg.color = CLOTH
			bg.size = Vector2(root.size)
			root.add_child(bg)
			var holder := Control.new()
			holder.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
			holder.position = Vector2(30, 30)
			bg.add_child(holder)
			var card: Control
			if kind[1] == null:
				card = (load("res://src/ui/components/card_face/card_face.tscn") as PackedScene).instantiate()
				card.get_node("Body/Shadow").visible = false
			else:
				card = (load("res://src/ui/components/card_back/card_back.tscn") as PackedScene).instantiate()
				card.set("back_texture", kind[1])
				card.get_node("Body/Shadow").visible = false
			card.custom_minimum_size = card_size
			card.size = card_size
			holder.add_child(card)
			await RenderingServer.frame_post_draw
			await RenderingServer.frame_post_draw
			var image := root.get_texture().get_image()
			var box := _drawn_box(image, Rect2i(10, 10, int(card_size.x) + 40, int(card_size.y) + 40))
			_report.append("  %dx%d %-14s box x%d..%d y%d..%d = %dx%d centre (%.1f, %.1f) corner inset %d" % [
				card_size.x, card_size.y, kind[0], box[0], box[1], box[2], box[3], box[1] - box[0] + 1, box[3] - box[2] + 1,
				(box[0] + box[1]) * 0.5, (box[2] + box[3]) * 0.5, box[4]])
			strip.blit_rect(image, Rect2i(20, 20, int(card_size.x) + 20, int(card_size.y) + 20), Vector2i(x, row * 260 + 10))
			x += int(card_size.x) + 30
			bg.queue_free()
			await process_frame
		row += 1
	strip.save_png(OUT.path_join("outline-face-vs-backs.png"))
	await _shadow_match()
	# Flying card: its shadow panel against the card, as table_motion poses it.
	var flight := (load("res://src/game/scenes/table/flying_card.tscn") as PackedScene).instantiate() as Control
	root.add_child(flight)
	var flight_card := flight.get_node("Card") as Control
	var flight_shadow := flight.get_node("Shadow") as Control
	_report.append("  flying_card: card %s, shadow %s (corner radius %d)" % [flight_card.size, flight_shadow.size,
		((flight_shadow as Panel).get_theme_stylebox("panel") as StyleBoxFlat).corner_radius_top_left])
	flight.queue_free()
	await process_frame


## The card's own soft shadow (`Body/Shadow`, on under the packet's fan and in flights) of the face and
## of a back, drawn as a flight draws them: same size, both sides of a flip. Shadow pixels outside the
## card must match, or the shadow jumps when the card turns over.
func _shadow_match() -> void:
	var card_size := Vector2(120, 172)
	var shots: Array[Image] = []
	for kind in ["face", "back"]:
		var bg := ColorRect.new()
		bg.color = CLOTH
		bg.size = Vector2(root.size)
		root.add_child(bg)
		var card: Control
		if kind == "face":
			card = (load("res://src/ui/components/card_face/card_face.tscn") as PackedScene).instantiate()
		else:
			card = (load("res://src/ui/components/card_back/card_back.tscn") as PackedScene).instantiate()
			card.set("back_texture", DECK.backs[0])
		card.custom_minimum_size = card_size
		card.size = card_size
		card.position = Vector2(40, 40)
		bg.add_child(card)
		await RenderingServer.frame_post_draw
		await RenderingServer.frame_post_draw
		shots.append(root.get_texture().get_image())
		bg.queue_free()
		await process_frame
	var worst := 0.0
	var differing := 0
	var card_rect := Rect2i(40, 40, int(card_size.x), int(card_size.y))
	for y in range(10, 40 + int(card_size.y) + 30):
		for x in range(10, 40 + int(card_size.x) + 30):
			if card_rect.has_point(Vector2i(x, y)):
				continue
			var a := shots[0].get_pixel(x, y)
			var b := shots[1].get_pixel(x, y)
			var d := maxf(absf(a.r - b.r), maxf(absf(a.g - b.g), absf(a.b - b.b)))
			worst = maxf(worst, d)
			if d > 1.0 / 255.0:
				differing += 1
	_report.append("  card shadow face vs back (120x172, outside the card): differing px=%d, max diff=%d/255" % [
		differing, roundi(worst * 255.0)])


## [left, right, top, bottom, corner inset] of what differs from the cloth inside `area`.
func _drawn_box(image: Image, area: Rect2i) -> Array:
	var drawn := func(x: int, y: int) -> bool:
		var c := image.get_pixel(x, y)
		return absf(c.r - CLOTH.r) + absf(c.g - CLOTH.g) + absf(c.b - CLOTH.b) > 0.15
	var left := area.end.x
	var right := area.position.x
	var top := area.end.y
	var bottom := area.position.y
	for y in range(area.position.y, area.end.y):
		for x in range(area.position.x, area.end.x):
			if drawn.call(x, y):
				left = mini(left, x)
				right = maxi(right, x)
				top = mini(top, y)
				bottom = maxi(bottom, y)
	var inset := 0
	while inset < 40 and not drawn.call(left + inset, top + inset):
		inset += 1
	return [left, right, top, bottom, inset]


func _rect(texture: Texture2D, filter: CanvasItem.TextureFilter) -> TextureRect:
	var rect := TextureRect.new()
	rect.texture = texture
	rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	rect.stretch_mode = TextureRect.STRETCH_SCALE
	rect.texture_filter = filter
	return rect


## Flying cards (the table's own flying_card.tscn) of a seat stack, a packet and a pile size, drawn
## 1:1 on the cloth; each frame is posed by hand so the sequence is the same on every run.
func _bench(motion_dir: String) -> void:
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
	root.size = BENCH_SIZE
	var bench := ColorRect.new()
	bench.color = CLOTH
	bench.size = Vector2(BENCH_SIZE)
	root.add_child(bench)
	var layer := Control.new()  # As Table/Motion: linear filtering with mipmaps for everything in it.
	layer.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	layer.size = bench.size
	bench.add_child(layer)
	var sizes: Array[Vector2] = [Vector2(22, 31), Vector2(60, 84), Vector2(120, 172)]
	var cards: Array[Control] = []
	for card_size in sizes:
		var node := (load("res://src/game/scenes/table/flying_card.tscn") as PackedScene).instantiate() as Control
		(node.get_node("Card/Back") as CardBack).back_texture = _forced
		(node.get_node("Card/Face") as CardFace).card = 44
		layer.add_child(node)
		node.size = card_size
		var card := node.get_node("Card") as Control
		card.size = card_size
		card.pivot_offset = card_size * 0.5
		var shadow := node.get_node("Shadow") as Control
		shadow.size = card_size
		shadow.pivot_offset = card_size * 0.5
		shadow.position = Vector2(3, 4)
		cards.append(node)
	await process_frame
	for frame in BENCH_FRAMES:
		var t := float(frame) / (BENCH_FRAMES - 1)
		for i in cards.size():
			_pose_bench(cards[i], sizes[i], i, t)
		await RenderingServer.frame_post_draw
		_check_frame(layer)
		root.get_texture().get_image().save_png(motion_dir.path_join("bench-%03d.png" % frame))
	_report.append("  bench: %d frames, cards %s" % [BENCH_FRAMES, sizes])
	# Shimmer: the smallest card (a seat stack's size) glides in sub-pixel steps, turns slowly and
	# zooms slowly. Measure = mean per-pixel change between neighbouring frames in the card's area,
	# relative to the card's contrast against the cloth: smooth motion changes pixels a little and
	# evenly; aliasing (lattice / grain sampled too sparsely) makes them jump. Game filter vs linear.
	var card := cards[0]
	var art := card.get_node("Card/Back/Body/Art") as CanvasItem
	for i in cards.size():
		cards[i].visible = i == 0
	(card.get_node("Shadow") as Control).visible = false
	(card.get_node("Card/Back") as Control).visible = true
	(card.get_node("Card/Face") as Control).visible = false
	var card_rect := card.get_node("Card") as Control
	for filter in [CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS, CanvasItem.TEXTURE_FILTER_LINEAR]:
		art.texture_filter = filter
		for motion in ["glide", "turn", "zoom"]:
			var previous: Image = null
			var change := 0.0
			var contrast := 0.0
			for frame in 60:
				card.position = Vector2(200.0, 150.0) + (Vector2(0.37, 0.23) * frame if motion == "glide" else Vector2.ZERO)
				card_rect.rotation = frame * 0.004 if motion == "turn" else 0.0
				card_rect.scale = Vector2.ONE * (1.0 + frame * 0.004 if motion == "zoom" else 1.0)
				await RenderingServer.frame_post_draw
				var image := root.get_texture().get_image().get_region(Rect2i(186, 136, 64, 64))
				contrast += _contrast(image)
				if previous != null:
					change += _difference(image, previous)
				previous = image
			_report.append("  shimmer %s %-5s: frame-to-frame change %.2f%% of the card's contrast" % [
				"mipmaps (game)" if filter == CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS else "linear (no mips)", motion,
				100.0 * (change / 59.0) / maxf(contrast / 60.0, 1e-6)])
	art.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	bench.queue_free()
	await process_frame


## Glide across, turn, zoom (lift and land) and turn over twice (back → face → back), like a flight.
func _pose_bench(node: Control, card_size: Vector2, index: int, t: float) -> void:
	var lane: float = [80.0, 210.0, 420.0][index]
	var x := lerpf(120.0, BENCH_SIZE.x - 140.0, t)
	var lift := sin(t * PI * 2.0) * 0.25
	node.position = Vector2(x, lane - absf(lift) * 40.0) - card_size * 0.5
	var card := node.get_node("Card") as Control
	# Seat-stack-sized cards never turn over in the game (their face is not laid out for 22 px).
	var flip := fposmod(t * 2.0, 1.0) if index > 0 else 0.0
	var turned := absf(cos(flip * PI))
	var face_up := flip >= 0.5 and t < 0.5
	(card.get_node("Face") as Control).visible = face_up
	(card.get_node("Back") as Control).visible = not face_up
	card.rotation = sin(t * TAU) * 0.6
	card.scale = Vector2(maxf(0.035, turned), 1.0) * (1.0 + absf(lift))
	var shadow := node.get_node("Shadow") as Control
	shadow.rotation = card.rotation
	shadow.scale = card.scale
	shadow.position = Vector2(3, 4 + absf(lift) * 30.0)


## Summed difference from the cloth colour: the card's visible "weight".
func _contrast(image: Image) -> float:
	var sum := 0.0
	for y in image.get_height():
		for x in image.get_width():
			var c := image.get_pixel(x, y)
			sum += absf(c.r - CLOTH.r) + absf(c.g - CLOTH.g) + absf(c.b - CLOTH.b)
	return sum


func _difference(a: Image, b: Image) -> float:
	var sum := 0.0
	for y in a.get_height():
		for x in a.get_width():
			var p := a.get_pixel(x, y)
			var q := b.get_pixel(x, y)
			sum += absf(p.r - q.r) + absf(p.g - q.g) + absf(p.b - q.b)
	return sum
