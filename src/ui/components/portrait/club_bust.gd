@tool
class_name ClubBust
extends Portrait

## Same avatar IDs as Portrait. Keep the atlas visible until the optional illustration arrives.
const DIRECTORY := "res://assets/art/noir/busts/"
## Web export writes the available IDs. Native builds use the resource index.
const INDEX := "res://busts.txt"
static var _available: PackedStringArray
static var web_root := ""
static var _cache: Dictionary[int, Texture2D] = {}

@export var download: HTTPRequest
@export var tilt: Tilt
@export_range(0.0, 1.0) var monochrome := 0.0
@export_range(0.0, 1.0) var fade := 0.32
var _atlas: AtlasTexture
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
		elif download.request(web_root + "bust-%d.webp" % portrait_id) == OK:
			_pending = portrait_id


static func has_bust(id: int) -> bool:
	if web_root.is_empty():
		return ResourceLoader.exists(DIRECTORY + str(id) + ".webp")
	if _available.is_empty() and FileAccess.file_exists(INDEX):
		_available = FileAccess.get_file_as_string(INDEX).split(",", false)
	return str(id) in _available


func _received(result: int, status: int, _headers: PackedStringArray, data: PackedByteArray) -> void:
	var id := _pending
	_pending = -1
	if id != portrait_id or result != HTTPRequest.RESULT_SUCCESS or status != 200:
		return
	var image := Image.new()
	if image.load_webp_from_buffer(data) != OK:
		return
	if _cache.size() >= 8:
		_cache.erase(_cache.keys()[0])
	_cache[id] = ImageTexture.create_from_image(image)
	face.texture = _cache[id]
