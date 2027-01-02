extends TestCase

## App/Platform: every build opens its own branch and only it; stores hear when the game can be played.

const BUILDS := {
	"site": [["web", "web_windows"], ["Web", "Site"], "web", "site"],
	"itch": [["web", "web_android", "itch"], ["Web", "Itch"], "web", "itch"],
	"yandex": [["web", "yandex"], ["Web", "YandexGames"], "web", "yandex"],
	"vk": [["web", "vk"], ["Web", "Vk"], "web", "vk"],
	"telegram": [["web", "web_ios", "telegram"], ["Web", "Telegram"], "web", "telegram"],
	"apk": [["mobile", "android"], ["Mobile", "Android"], "android", ""],
	"google_play": [["mobile", "android", "google_play"], ["Mobile", "Android", "GooglePlay"], "android", "google_play"],
	"rustore": [["mobile", "android", "rustore"], ["Mobile", "Android", "RuStore"], "android", "rustore"],
	"ios": [["mobile", "ios"], ["Mobile", "Ios"], "ios", "app_store"],
	"pc": [["pc", "windows"], ["Desktop"], "desktop", ""],
	"steam": [["pc", "windows", "steam"], ["Desktop", "Steam"], "desktop", "steam"],
}
const Lean := preload("res://addons/platform_export/lean_textures.gd")
const WebExporter := preload("res://addons/platform_export/web_exporter.gd")
const CONFIG := "res://src/game/hfsm/app_hfsm.json"


func test_every_build_opens_its_own_branch() -> void:
	for build: String in BUILDS:
		var caps := PlatformCaps.new()
		var hfsm := _open(BUILDS[build][0], caps)
		expect_eq(_open_states(hfsm), BUILDS[build][1], "%s: open branch" % build)
		expect_eq([caps.platform, caps.store], [BUILDS[build][2], BUILDS[build][3]], "%s: what the game is told" % build)
		hfsm.clear()


func test_every_platform_state_has_a_context() -> void:
	for state: HfsmStateNode in _states(HfsmLoader.load_tree(CONFIG).map_states["Platform"]):
		expect(PlatformContexts.all().has(state.bindings.get("context", "")), "%s is wired" % state.name)


func test_store_presets_match_the_branches() -> void:
	var presets := ConfigFile.new()
	expect_eq(presets.load("res://export_presets.cfg"), OK, "presets are read")
	var marks: Array = []
	for section in presets.get_sections():
		if not section.ends_with(".options"):
			marks.append_array(str(presets.get_value(section, "custom_features", "")).split(",", false))
	for context: Script in [WebContext, AndroidContext, DesktopContext]:
		for feature: String in context.get_script_constant_map()["BRANCHES"]:
			expect(feature in marks, "a preset builds for %s" % feature)


func test_store_hears_ready_once_and_its_pause_silences_the_game() -> void:
	var context := YandexGamesContext.new({"features": ["web", "yandex"]})
	context._enter()
	context.on_event("ev.open_online", {})
	expect(not context._ready_sent, "nothing to play yet")
	context.on_event("ev.open_menu", {})
	expect(context._ready_sent, "the menu can be played")
	context.pause(true)
	expect(AudioServer.is_bus_mute(0), "silent under an advert")
	context.deinit()
	expect(not AudioServer.is_bus_mute(0), "a closed store never leaves the game silent")


func test_music_comes_with_the_late_content() -> void:
	var root: Node = load("res://src/game/scenes/app_root/root.tscn").instantiate()
	var path: String = root.music_scene
	expect(ResourceLoader.exists(path), "the music scene is where the root looks for it")
	root.music_scene = ""
	tree.root.add_child(root)
	root.initialize({})
	expect(not root.has_node("Music"), "starts without the music")
	root.music_scene = path
	root.root_events.ev_late_content.emit()
	root.root_events.ev_late_content.emit()
	var players := root.get_children().filter(func(node: Node) -> bool: return node is AudioStreamPlayer and node.name.begins_with("Music"))
	expect_eq(players.size(), 1, "one music player")
	root.deinit()
	root.queue_free()
	await tree.process_frame


func test_light_texture_looks_the_same_and_its_stand_in_keeps_the_size() -> void:
	var source := "res://assets/art/noir/trophy.webp"
	var bytes := FileAccess.get_file_as_bytes(WebExporter._imported_file(source))
	var lean := Lean.shrink(bytes, FileAccess.get_file_as_bytes(source))
	expect(not lean.is_empty() and lean.size() < bytes.size() / 2, "much lighter: %d of %d" % [lean.size(), bytes.size()])
	var full := _texture(bytes)
	expect(Lean.looks_same(full.get_image(), _texture(lean).get_image()), "the eye sees no difference")
	var stand_in := _texture(Lean.smaller(lean, 2, 0.8))
	expect_eq(stand_in.get_size(), full.get_size(), "a stand-in is drawn as large as the real one")
	expect_eq(stand_in.get_image().get_width(), full.get_width() / 2, "at half resolution")
	var rough := _texture(Lean.smaller(lean, 4, 0.8))
	expect_eq(rough.get_size(), full.get_size(), "a quarter is drawn as large too")
	expect_eq(rough.get_image().get_width(), full.get_width() / 4, "at a quarter of the resolution")


func test_places_of_the_web_exporter_exist() -> void:
	for place: String in WebExporter.FIRST_SEEN + WebExporter.LATER_SEEN + WebExporter.FIRST_HEARD + WebExporter.LATER_HEARD:
		expect(FileAccess.file_exists(place) or DirAccess.dir_exists_absolute(place), place)


func test_only_the_web_leaves_something_for_later() -> void:
	var presets := ConfigFile.new()
	presets.load("res://export_presets.cfg")
	for section in presets.get_sections():
		if section.ends_with(".options"):
			continue
		var web: bool = presets.get_value(section, "platform") == "Web"
		var mode: int = presets.get_value(section, "script_export_mode")
		expect_eq(mode, 1 if web else 2, "scripts of %s" % presets.get_value(section, "name"))
	for other in ["desktop", "mobile", "store"]:
		var code := FileAccess.get_file_as_string("res://addons/platform_export/%s_exporter.gd" % other)
		expect(not code.is_empty() and not code.contains("late.json") and not code.contains("lean_textures"), "%s is whole" % other)


func test_late_sound_reaches_those_who_hold_the_stand_in() -> void:
	var full: AudioStreamWAV = load("res://assets/audio/sfx/accents/win.wav")
	var held := AudioStreamWAV.new()
	LatePack.swap_sound(held, full)
	expect_eq(held.get_length(), full.get_length(), "the same length")
	expect_eq(held.data.size(), full.data.size(), "the same sound")


func test_only_a_whole_pack_of_this_version_is_mounted() -> void:
	var path := "user://test_late.pck"
	var packer := PCKPacker.new()
	packer.pck_start(path)
	packer.add_file("res://test_late_pack.txt", "res://platforms/web/head.html")
	packer.flush()
	var body := FileAccess.get_file_as_bytes(path)
	var md5 := FileAccess.get_md5(path)
	expect(not LatePack.mount(path, body, "0".repeat(32)), "a pack of another version stays out")
	expect(not LatePack.mount(path, body.slice(0, body.size() / 2), md5), "half a pack stays out")
	expect(not FileAccess.file_exists("res://test_late_pack.txt"), "nothing was mounted")
	expect(LatePack.mount(path, body, md5), "the right one is mounted")
	expect(FileAccess.file_exists("res://test_late_pack.txt"), "its files are in the game")


func test_page_has_only_the_sdk_of_its_store() -> void:
	var sdk := {"yandex": "/sdk.js", "vk": "vk-bridge", "telegram": "telegram-web-app"}
	for store: String in sdk:
		var page: String = WebExporter.page_head(store)
		for other: String in sdk:
			expect_eq(page.contains(sdk[other]), other == store, "%s in the page of %s" % [other, store])
	expect(not WebExporter.page_head("").contains("bcStore"), "the own site has no store")


## `tools/precompress.py` writes the list of packed files there.
func test_page_has_one_place_for_the_packed_files() -> void:
	for store in ["", "itch", "yandex", "vk"]:
		expect_eq(WebExporter.page_head(store).count("const PACKED=[];"), 1, "the page of '%s'" % store)


func _texture(bytes: PackedByteArray) -> CompressedTexture2D:
	var path := "user://test_platforms.ctex"
	var file := FileAccess.open(path, FileAccess.WRITE)
	file.store_buffer(bytes)
	file.close()
	var texture := CompressedTexture2D.new()
	texture.load(path)
	DirAccess.remove_absolute(path)
	return texture


func _open(features: Array, caps: PlatformCaps) -> HFSM:
	var hfsm := HFSM.new(HfsmLoader.load_tree(CONFIG), {"context": PlatformContexts.all().merged({"DevContext": DevContext})})
	hfsm.add_event("ev.open_platform", {
		"platform_caps": caps, "root_events": RootEvents.new(), "tilt": Tilt.new(), "features": features,
	})
	return hfsm


func _open_states(hfsm: HFSM) -> Array:
	var names: Array = []
	for state in _states(hfsm.tree.map_states["Platform"]):
		if state.is_active and state.name != "Platform":
			names.append(state.name)
	return names


func _states(from: HfsmStateNode) -> Array:
	var found: Array = [from]
	for child: HfsmStateNode in from.children.values():
		found.append_array(_states(child))
	return found
