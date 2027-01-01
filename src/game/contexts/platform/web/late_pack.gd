class_name LatePack
extends RefCounted

## Downloads the packs that the web exporter (`addons/platform_export/web_exporter.gd`) puts beside the page and
## mounts them one after another, so the first load stays small. Until then the game has stand-ins: the same
## pictures at half resolution, silent sounds, no music. Nothing waits for the packs: on a broken line the game
## stays as it started.
## The page keeps the packs on the device (`platforms/web/head.html`): from the second visit on they are mounted
## before the first screen and there are no stand-ins. The md5 in the list keeps out packs of another version.

## [{file, md5, refresh: [resources to swap in place]}] in the order of download. No list (the editor, a native
## build) = everything is already here.
const LIST := "res://late.json"
## In memory, for this run.
const FOLDER := "/tmp/"
const RETRY_SEC := 20.0
const TRIES := 3
## A large picture takes a while to unpack, so the swaps are spread over frames.
const FRAMES_PER_PICTURE := 1

var _window: JavaScriptObject = null
var _on_loaded := JavaScriptBridge.create_callback(_loaded)
var _tree: SceneTree = null
var _page_url := ""
var _fetching := false
var _events: RootEvents = null
var _queue: Array = []
var _tries := 0


## Before the first screen: mounts what the device has kept.
func open(tree: SceneTree, page_url: String, events: RootEvents) -> void:
	if not FileAccess.file_exists(LIST):
		return
	_page_url = page_url
	_events = events
	_queue = JSON.parse_string(FileAccess.get_file_as_string(LIST))
	_tree = tree
	_window = JavaScriptBridge.get_interface("window")
	var missing: Array = []
	var refresh: Array = []
	for pack: Dictionary in _queue:
		var body: Variant = _window.bcTake(_name_of(pack))
		if body != null and mount(FOLDER + str(pack.file), JavaScriptBridge.js_buffer_to_packed_byte_array(body), pack.md5):
			refresh.append_array(pack.refresh)
		else:
			missing.append(pack)
	_window.bcForget()
	if missing.size() == _queue.size():
		return
	_queue = missing
	_events.ev_late_content.emit()
	_refresh(refresh)


## The rest, once per run; later calls do nothing.
func fetch() -> void:
	if _fetching or _window == null:
		return
	_fetching = true
	_next()


func stop() -> void:
	_window = null


func _next() -> void:
	_tries = 0
	if _queue.is_empty():
		stop()
	else:
		_request()


## By the browser itself (`bcFetch` of `platforms/web/head.html`): `HTTPRequest` takes a small piece per frame, so
## a slow phone would wait for megabytes longer than its line needs.
func _request() -> void:
	if _window == null:
		return
	_tries += 1
	_window.bcFetch(_page_url, _name_of(_queue[0]), _tries > 1, _on_loaded)


## `args[0]` = ArrayBuffer, null = no answer.
func _loaded(args: Array) -> void:
	if _window == null:
		return
	if args[0] == null:
		_retry()
		return
	var body := JavaScriptBridge.js_buffer_to_packed_byte_array(args[0])
	var pack: Dictionary = _queue[0]
	if not mount(FOLDER + str(pack.file), body, pack.md5):
		push_warning("late pack: cannot mount %s" % pack.file)
		_retry()
		return
	_queue.pop_front()
	await _refresh(pack.refresh)
	_events.ev_late_content.emit()
	if _window != null:
		_next()


static func _name_of(pack: Dictionary) -> String:
	return "%s?v=%s" % [pack.file, pack.md5]


## Only a whole pack of this very version.
static func mount(path: String, body: PackedByteArray, md5: String) -> bool:
	var hashing := HashingContext.new()
	hashing.start(HashingContext.HASH_MD5)
	if body.is_empty() or hashing.update(body) != OK or hashing.finish().hex_encode() != md5:
		return false
	var file := FileAccess.open(path, FileAccess.WRITE)
	if file == null:
		return false
	file.store_buffer(body)
	file.close()
	return ProjectSettings.load_resource_pack(path, true)


## Those not loaded yet will come in full by themselves.
func _refresh(paths: Array) -> void:
	for path: String in paths:
		if _window == null:
			return
		if not ResourceLoader.has_cached(path):
			continue
		var live := load(path)
		if live is CompressedTexture2D:
			live.load(live.load_path)
			for i in FRAMES_PER_PICTURE:
				await _tree.process_frame
		elif live is AudioStreamWAV:
			swap_sound(live, ResourceLoader.load(path, "", ResourceLoader.CACHE_MODE_IGNORE))


## Everyone who holds the stand-in gets the sound.
static func swap_sound(live: AudioStreamWAV, full: AudioStreamWAV) -> void:
	for property in ["format", "stereo", "mix_rate", "loop_mode", "loop_begin", "loop_end", "data"]:
		live.set(property, full.get(property))


func _retry() -> void:
	if _window == null:
		return
	if _tries >= TRIES:
		push_warning("late pack: no answer for %s" % _queue[0].file)
		stop()
		return
	_tree.create_timer(RETRY_SEC).timeout.connect(_request)
