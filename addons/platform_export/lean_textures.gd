@tool
extends RefCounted

## Smaller copies of the imported textures for a web build. The importer stores pictures losslessly, even those
## whose source is already a lossy WebP, so most of the weight is exact noise nobody sees.
## For each picture it takes the smallest that `looks_same`: the WebP of the source as it is (the very pixels of
## the artist's file) or a lossy WebP of the lowest quality that passes.
## Otherwise the imported file stays. Results are cached by content, so only changed pictures cost time.

const CACHE := "res://.godot/lean_textures/"
## Part of the cache key: raise it after any change of the rules below.
const VERSION := 4
const QUALITIES: Array[float] = [0.82, 0.88, 0.92, 0.95, 0.98]
## Brightness at full size, dB: the eye sees detail in it.
const MIN_LUMA_DB := 40.0
## Colour at half size, dB: WebP keeps colour at half resolution, as the eye does.
const MIN_COLOR_DB := 38.0
## A copy is worth it from this share of the imported size down.
const MAX_SHARE := 0.92
const MAGIC := "GST2"
## Header of a `.ctex` before the description of the pictures, then format, sizes, mipmaps, pixel format.
const HEAD := 36
const DATA_WEBP := 2


## {imported .ctex: source picture} → {imported .ctex: bytes}; only those that got smaller.
static func build(textures: Dictionary) -> Dictionary:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(CACHE))
	var paths := textures.keys()
	var results: Array[PackedByteArray] = []
	results.resize(paths.size())
	var work := func(i: int) -> void:
		results[i] = _lean(paths[i], textures[paths[i]])
	var task := WorkerThreadPool.add_group_task(work, paths.size(), maxi(1, OS.get_processor_count() / 2))
	WorkerThreadPool.wait_for_group_task_completion(task)
	var lean := {}
	for i in paths.size():
		if not results[i].is_empty():
			lean[paths[i]] = results[i]
	return lean


## Empty = the imported file is the best there is.
static func _lean(path: String, source: String) -> PackedByteArray:
	var bytes := FileAccess.get_file_as_bytes(path)
	var key := "%d|%s|%s" % [VERSION, FileAccess.get_md5(path), FileAccess.get_md5(source)]
	var cached := CACHE + key.md5_text() + ".ctex"
	if FileAccess.file_exists(cached):
		return FileAccess.get_file_as_bytes(cached)
	var result := shrink(bytes, FileAccess.get_file_as_bytes(source) if source.get_extension() == "webp" else PackedByteArray())
	var file := FileAccess.open(cached, FileAccess.WRITE)
	if file != null:
		file.store_buffer(result)
	return result


## A lossless `.ctex` → the same file with lossy pictures, or empty when nothing is gained.
static func shrink(bytes: PackedByteArray, source_webp: PackedByteArray) -> PackedByteArray:
	if bytes.size() < HEAD + 20 or bytes.slice(0, 4).get_string_from_ascii() != MAGIC or bytes.decode_u32(HEAD) != DATA_WEBP:
		return PackedByteArray()
	var out := bytes.slice(0, HEAD + 16)
	var at := HEAD + 16
	for level in bytes.decode_u32(HEAD + 8) + 1:
		var size := bytes.decode_u32(at)
		var packed := bytes.slice(at + 4, at + 4 + size)
		at += 4 + size
		var lean := _shrink_picture(packed, source_webp if level == 0 else PackedByteArray())
		out.resize(out.size() + 4)
		out.encode_u32(out.size() - 4, lean.size())
		out.append_array(lean)
	return out if out.size() <= bytes.size() * MAX_SHARE else PackedByteArray()


static func _shrink_picture(packed: PackedByteArray, source_webp: PackedByteArray) -> PackedByteArray:
	var original := Image.new()
	if original.load_webp_from_buffer(packed) != OK:
		return packed
	var best := packed
	if not source_webp.is_empty() and source_webp.size() < packed.size() and _passes(original, source_webp):
		best = source_webp
	for quality in QUALITIES:
		var lossy := original.save_webp_to_buffer(true, quality)
		if lossy.size() >= best.size():
			break
		if _passes(original, lossy):
			return lossy
	return best


static func _passes(original: Image, webp: PackedByteArray) -> bool:
	var copy := Image.new()
	return copy.load_webp_from_buffer(webp) == OK and copy.get_size() == original.get_size() and looks_same(original, copy)


## Over black and over white: that is where a changed edge or a halo of a cut-out shows.
static func looks_same(a: Image, b: Image) -> bool:
	for back: Color in [Color.BLACK, Color.WHITE]:
		if _db(_over(a, back), _over(b, back), true) < MIN_LUMA_DB:
			return false
		if _db(_over(_half(a), back), _over(_half(b), back), false) < MIN_COLOR_DB:
			return false
	return true


static func _db(a: Image, b: Image, luma: bool) -> float:
	var metrics := a.compute_image_metrics(b, luma)
	return 99.0 if metrics["mean_squared"] == 0.0 else float(metrics["peak_snr"])


## Scaled as the GPU does it, straight alpha: hidden colours of transparent pixels leak into the edges.
static func _half(image: Image) -> Image:
	var half := image.duplicate() as Image
	half.resize(maxi(1, image.get_width() / 2), maxi(1, image.get_height() / 2), Image.INTERPOLATE_BILINEAR)
	return half


static func _over(image: Image, back: Color) -> Image:
	var top := image.duplicate() as Image
	top.convert(Image.FORMAT_RGBA8)
	var out := Image.create_empty(top.get_width(), top.get_height(), false, Image.FORMAT_RGBA8)
	out.fill(back)
	out.blend_rect(top, Rect2i(Vector2i.ZERO, top.get_size()), Vector2i.ZERO)
	return out


## The same texture with the picture `times` smaller on each side: the header keeps the real size, so it is drawn
## as large as the full one. Empty = not a picture that can be made smaller.
static func smaller(bytes: PackedByteArray, times: int, quality: float) -> PackedByteArray:
	if bytes.size() < HEAD + 20 or bytes.decode_u32(HEAD) != DATA_WEBP:
		return PackedByteArray()
	var image := Image.new()
	var size := bytes.decode_u32(HEAD + 16)
	if image.load_webp_from_buffer(bytes.slice(HEAD + 20, HEAD + 20 + size)) != OK:
		return PackedByteArray()
	var small := Vector2i(maxi(1, image.get_width() / times), maxi(1, image.get_height() / times))
	image.resize(small.x, small.y, Image.INTERPOLATE_LANCZOS)
	var levels: Array[PackedByteArray] = [image.save_webp_to_buffer(true, quality)]
	if bytes.decode_u32(HEAD + 8) > 0:
		while image.get_width() > 1 or image.get_height() > 1:
			image.resize(maxi(1, image.get_width() / 2), maxi(1, image.get_height() / 2), Image.INTERPOLATE_BILINEAR)
			levels.append(image.save_webp_to_buffer(true, quality))
	var out := bytes.slice(0, HEAD + 16)
	out.encode_u16(HEAD + 4, small.x)
	out.encode_u16(HEAD + 6, small.y)
	out.encode_u32(HEAD + 8, levels.size() - 1)
	for level in levels:
		out.resize(out.size() + 4)
		out.encode_u32(out.size() - 4, level.size())
		out.append_array(level)
	return out
