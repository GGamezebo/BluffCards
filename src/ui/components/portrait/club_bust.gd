@tool
class_name ClubBust
extends Portrait

## Same avatar IDs as Portrait. On the web the illustration is downloaded: the place stays empty until it fades in,
## because the face of the atlas is framed differently and a swap in sight looks like a jump. The atlas is shown
## when the download fails or takes longer than `patience_sec`; then it stays until the next showing.
const DIRECTORY := "res://assets/art/noir/busts/"
## Web export writes the available IDs. Native builds use the resource index.
const INDEX := "res://busts.txt"
static var _available: PackedStringArray
static var web_root := ""
static var _cache: Dictionary[int, Texture2D] = {}
## Three places of every table of «Лидеры» and the profile, ~0.6 MB each.
const CACHE_SIZE := 24

@export var download: HTTPRequest
@export var tilt: Tilt
@export_range(0.0, 1.0) var monochrome := 0.0
@export_range(0.0, 1.0) var fade := 0.32
@export_group("Download")
@export var patience_sec := 2.5
@export var appear_sec := 0.2
var _atlas: AtlasTexture
## The atlas is what the player looks at now.
var _gave_up := false
var _appear: Tween
var _patience: Tween
var _pending := -1
var _shown := -1
var _initialized := false


func _ready() -> void:
	if _initialized:
		_watch()
		return
	_initialized = true
	_atlas = face.texture as AtlasTexture
	face.material = face.material.duplicate()
	download.request_completed.connect(_received)
	visibility_changed.connect(_watch)
	face.resized.connect(_update_size)
	_update_size()
	_watch()


func _update_size() -> void:
	(face.material as ShaderMaterial).set_shader_parameter("box", face.size.max(Vector2.ONE))


func _watch() -> void:
	var active := is_visible_in_tree() and not Engine.is_editor_hint()
	tilt.watch(self, active)
	set_process(active)
	if not active:
		_gave_up = false
	_refresh.call_deferred()


func _exit_tree() -> void:
	if tilt:
		tilt.watch(self, false)


func _process(_delta: float) -> void:
	(face.material as ShaderMaterial).set_shader_parameter("lean", tilt.lean)


func _refresh() -> void:
	if _atlas == null or not is_inside_tree():
		return
	if _shown != portrait_id:
		if _pending >= 0:
			download.cancel_request()
			_pending = -1
		_shown = portrait_id
		_gave_up = false
		_reveal(false)
		face.texture = _atlas
		super._refresh()
	var shader := face.material as ShaderMaterial
	shader.set_shader_parameter("mono", monochrome)
	shader.set_shader_parameter("fade", fade)
	if not is_visible_in_tree() or _pending >= 0:
		return
	if portrait_id in [0, 1]:
		face.texture = load("res://assets/art/noir/profile/%s.png" % ("masha" if portrait_id == 1 else "fedora"))
	elif has_bust(portrait_id):
		if web_root.is_empty():
			face.texture = load(DIRECTORY + str(portrait_id) + ".webp")
		elif _cache.has(portrait_id):
			face.texture = _cache[portrait_id]
			_reveal(false)
		elif download.request(url(portrait_id)) == OK:
			_pending = portrait_id
			if not _gave_up:
				_wait()


func _wait() -> void:
	_reveal(false)
	face.self_modulate.a = 0.0
	_patience = create_tween()
	_patience.tween_interval(patience_sec)
	_patience.tween_callback(_give_up)


func _give_up() -> void:
	if not _gave_up and face.self_modulate.a == 0.0:
		_gave_up = true
		_reveal(true)


func _reveal(softly: bool) -> void:
	for tween: Tween in [_appear, _patience]:
		if tween != null:
			tween.kill()
	if not softly or not is_visible_in_tree():
		face.self_modulate.a = 1.0
		return
	_appear = create_tween()
	_appear.tween_property(face, "self_modulate:a", 1.0, appear_sec).from(0.0)


static func has_bust(id: int) -> bool:
	if web_root.is_empty():
		return ResourceLoader.exists(DIRECTORY + str(id) + ".webp")
	if _available.is_empty() and FileAccess.file_exists(INDEX):
		_available = FileAccess.get_file_as_string(INDEX).split(",", false)
	return str(id) in _available


static func url(id: int) -> String:
	return web_root + "bust-%d.webp" % id


static func needs_download(id: int) -> bool:
	return not web_root.is_empty() and id not in [0, 1] and has_bust(id) and not _cache.has(id)


## The downloaded file → the cache. False = not a picture.
static func keep(id: int, data: PackedByteArray) -> bool:
	var image := Image.new()
	if image.load_webp_from_buffer(data) != OK:
		return false
	if not _cache.has(id) and _cache.size() >= CACHE_SIZE:
		_cache.erase(_cache.keys()[0])
	_cache[id] = ImageTexture.create_from_image(image)
	return true


func _received(result: int, status: int, _headers: PackedStringArray, data: PackedByteArray) -> void:
	var id := _pending
	_pending = -1
	if id != portrait_id:
		return
	if result != HTTPRequest.RESULT_SUCCESS or status != 200 or not keep(id, data):
		_give_up()
		return
	if _gave_up:
		return
	face.texture = _cache[id]
	_reveal(true)
