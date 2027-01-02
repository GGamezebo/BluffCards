@tool
extends "store_exporter.gd"

## Web builds of every store. The page = `platforms/web/head.html` + `platforms/web/<store>.html` (its SDK).
## The first download stays small, the look does not change:
##   - textures go lossy where nobody sees it (`lean_textures.gd`);
##   - scripts are not packed one by one: the host's gzip / Brotli packs them together, and tighter;
##   - heavy pictures start at half resolution (a quarter in windows opened later) and the sounds of a game silent; the real ones and the music come
##     in packs that `LatePack` fetches while the player is already in the menu: `first.pck` (the menu and the
##     sounds), `art.pck`, `music.pck`;
##   - portraits lie beside the page and are fetched one by one (`ClubBust`).

const Lean := preload("lean_textures.gd")

const PAGES := "res://platforms/web/"
## Main first: the page of a store only adds to it.
const HEAD := PAGES + "head.html"
## [{file, md5, refresh: [resources that were in the game as stand-ins]}] in the order of download, read by `LatePack`.
const LATE_LIST := "res://late.json"
const FIRST_PACK := "first.pck"
const ART_PACK := "art.pck"
const MUSIC_PACK := "music.pck"
const MUSIC := ["res://src/game/scenes/app_root/night_table.tscn", "res://assets/audio/music/"]
const SOUNDS := "res://assets/audio/sfx"
## Buttons and sheets sound from the first tap.
const FIRST_HEARD := ["res://assets/audio/sfx/ui/", "res://assets/audio/sfx/chips/",
	"res://assets/audio/sfx/cards/sheet_in.wav", "res://assets/audio/sfx/cards/sheet_out.wav"]
## Of those, heard only after a win or a gift.
const LATER_HEARD := ["res://assets/audio/sfx/chips/pour.wav"]
## Where textures live. Portraits (`ClubBust.DIRECTORY`) are never in the pack.
const ART_ROOTS := ["res://assets", "res://src"]
## On screen in the first seconds: their full size comes before everything else.
const FIRST_SEEN := ["res://assets/art/noir/hero.webp", "res://assets/art/noir/menu/"]
## Only in windows the player opens, so a smaller stand-in is enough until `art.pck` is here.
const LATER_SEEN := ["res://assets/art/noir/awards/", "res://assets/art/noir/club_card/", "res://assets/art/noir/cups/",
	"res://assets/art/noir/level_up/", "res://assets/art/noir/player_path/", "res://assets/art/noir/profile/",
	"res://assets/art/noir/rewards/", "res://assets/art/reactions/levels/"]
## Icons and loading screens: the page and the engine take the files themselves, no scene shows them.
const LAUNCH := ["res://assets/art/noir/launch/"]
## The loading picture of the page. Godot writes its own as a PNG five times heavier.
const SPLASH := "splash.webp"
const SHELL_IMAGE := "src=\"$GODOT_SPLASH\""
## The engine starts after the page has read the packs kept on the device (`bcKept` of head.html).
const SHELL_ENGINE := "const engine = new Engine(GODOT_CONFIG);"
const SHELL_WAIT := "\nconst startGame = engine.startGame.bind(engine);\nengine.startGame = (options) => window.bcKept.then(() => startGame(options));"
## Lighter pictures are not worth a second download, bytes.
const HEAVY := 12000
const STAND_IN_QUALITY := 0.8
## Silence instead of a late sound, bytes of 16-bit mono.
const SILENCE := 2048
const TEMP := "res://.godot/platform_export/"

## Imported file → bytes that go into the main pack instead of it.
var _replaced: Dictionary = {}
## Source picture → its imported file.
var _imported: Dictionary = {}
var _on := false
var _shell_ready := false


func _get_name() -> String:
	return "BluffCardsWeb"


func family() -> String:
	return "web"


func _supports_platform(platform: EditorExportPlatform) -> bool:
	return platform is EditorExportPlatformWeb


func _get_export_options_overrides(_platform: EditorExportPlatform) -> Dictionary:
	var preset := get_export_preset()
	return {
		"html/head_include": page_head(preset.get_custom_features() if preset != null else ""),
		"html/custom_html_shell": _shell(),
	}


## The page of the installed Godot with the light loading picture; "" = the page as it is.
func _shell() -> String:
	var path := TEMP + "shell.html"
	if _shell_ready:
		return path
	var version := Engine.get_version_info()
	var number := "%d.%d" % [version.major, version.minor] + (".%d" % version.patch if version.patch > 0 else "")
	var templates := EditorInterface.get_editor_paths().get_data_dir().path_join("export_templates/%s.%s" % [number, version.status])
	var zip := ZIPReader.new()
	if not _splash().ends_with(".webp") or zip.open(templates.path_join("web_nothreads_release.zip")) != OK:
		return ""
	var page := zip.read_file("godot.html").get_string_from_utf8()
	if not page.contains(SHELL_IMAGE):
		push_warning("The page of this Godot has no place for %s: the loading picture stays a PNG" % SPLASH)
		return ""
	if not page.contains(SHELL_ENGINE):
		push_warning("The page of this Godot starts the engine in another way: kept packs may come after the menu")
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(TEMP))
	var file := FileAccess.open(path, FileAccess.WRITE)
	file.store_string(page.replace(SHELL_IMAGE, "src=\"%s\"" % SPLASH).replace(SHELL_ENGINE, SHELL_ENGINE + SHELL_WAIT))
	file.close()
	_shell_ready = true
	return path


static func _splash() -> String:
	return str(ProjectSettings.get_setting("application/boot_splash/image.web", ""))


## `features` = custom features of the preset, comma-separated.
static func page_head(features: String) -> String:
	var head := FileAccess.get_file_as_string(HEAD)
	for feature in features.split(",", false):
		var page := PAGES + feature.strip_edges() + ".html"
		if FileAccess.file_exists(page):
			head += "\n" + FileAccess.get_file_as_string(page)
	return head


func _export_begin(features: PackedStringArray, _debug: bool, path: String, _flags: int) -> void:
	_on = is_mine(features)
	if not _on:
		return
	var folder := ProjectSettings.globalize_path(path.get_base_dir())
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(TEMP))
	if not _splash().is_empty():
		DirAccess.copy_absolute(ProjectSettings.globalize_path(_splash()), folder.path_join(SPLASH))
	_export_portraits(folder)
	var packs := {}
	for file: String in [FIRST_PACK, ART_PACK, MUSIC_PACK]:
		packs[file] = PCKPacker.new()
		if packs[file].pck_start(folder.path_join(file)) != OK:
			push_error("Cannot write " + file)
	var late := [
		{"file": FIRST_PACK, "refresh": []},
		{"file": ART_PACK, "refresh": []},
		{"file": MUSIC_PACK, "refresh": []},
	]
	_export_art(packs, late)
	_export_sounds(packs[FIRST_PACK], late[0].refresh)
	_export_music(packs[MUSIC_PACK])
	for pack: PCKPacker in packs.values():
		pack.flush()
	for entry: Dictionary in late:
		entry.md5 = FileAccess.get_md5(folder.path_join(entry.file))
	add_file(LATE_LIST, JSON.stringify(late).to_utf8_buffer(), false)


func _export_file(path: String, _type: String, _features: PackedStringArray) -> void:
	if not _on:
		return
	if path.begins_with(ClubBust.DIRECTORY) or _is_in(path, MUSIC) or _is_in(path, LAUNCH):
		skip()
	elif _replaced.has(_imported.get(path, "")):
		skip()
		add_file(_imported[path], _replaced[_imported[path]], false)
		add_file(path + ".import", _remap(path), false)


func _export_end() -> void:
	_replaced = {}
	_imported = {}
	_on = false


func _export_portraits(folder: String) -> void:
	var ids := PackedStringArray()
	for file in DirAccess.get_files_at(ClubBust.DIRECTORY):
		if file.get_extension() != "webp" or not file.get_basename().is_valid_int():
			continue
		var target := folder.path_join("bust-%s.webp" % file.get_basename())
		if DirAccess.copy_absolute(ProjectSettings.globalize_path(ClubBust.DIRECTORY + file), target) != OK:
			push_error("Cannot export " + target)
		else:
			ids.append(file.get_basename())
	add_file(ClubBust.INDEX, ",".join(ids).to_utf8_buffer(), false)


func _export_art(packs: Dictionary, late: Array) -> void:
	var textures := {}
	for root: String in ART_ROOTS:
		_collect(root, ".ctex", textures)
	var lean := Lean.build(textures)
	_replaced = lean.duplicate()
	for imported: String in textures:
		var source: String = textures[imported]
		_imported[source] = imported
		var full: PackedByteArray = lean.get(imported, FileAccess.get_file_as_bytes(imported))
		if full.size() < HEAVY:
			continue
		var stand_in := Lean.smaller(full, 4 if _is_in(source, LATER_SEEN) else 2, STAND_IN_QUALITY)
		if stand_in.is_empty() or stand_in.size() > full.size() / 2:
			continue
		var to := 0 if _is_in(source, FIRST_SEEN) else 1
		_replaced[imported] = stand_in
		_pack_bytes(packs[late[to].file], imported, full)
		late[to].refresh.append(source)


func _export_sounds(pack: PCKPacker, refresh: Array) -> void:
	var sounds := {}
	_collect(SOUNDS, ".sample", sounds)
	for imported: String in sounds:
		var source: String = sounds[imported]
		if _is_in(source, FIRST_HEARD) and not _is_in(source, LATER_HEARD):
			continue
		var silent := AudioStreamWAV.new()
		silent.format = AudioStreamWAV.FORMAT_16_BITS
		silent.data = PackedByteArray(range(SILENCE).map(func(_i: int) -> int: return 0))
		var path := TEMP + "silent.sample"
		if ResourceSaver.save(silent, path) != OK:
			push_error("Cannot write a silent sound")
			return
		_imported[source] = imported
		_replaced[imported] = FileAccess.get_file_as_bytes(path)
		pack.add_file(imported, imported)
		refresh.append(source)


func _export_music(pack: PCKPacker) -> void:
	for path: String in MUSIC:
		if not path.ends_with("/"):
			pack.add_file(path, path)
			continue
		var layers := {}
		_collect(path.trim_suffix("/"), ".oggvorbisstr", layers)
		for imported: String in layers:
			_pack_bytes(pack, layers[imported] + ".import", _remap(layers[imported]))
			pack.add_file(imported, imported)


## The packer takes only files.
func _pack_bytes(pack: PCKPacker, target: String, bytes: PackedByteArray) -> void:
	var path := TEMP + target.md5_text()
	var file := FileAccess.open(path, FileAccess.WRITE)
	file.store_buffer(bytes)
	file.close()
	pack.add_file(target, path)


## {imported file with this extension: its source} of a folder and everything in it.
func _collect(folder: String, extension: String, out: Dictionary) -> void:
	for child in DirAccess.get_directories_at(folder):
		var path := folder.path_join(child)
		if path + "/" != ClubBust.DIRECTORY:
			_collect(path, extension, out)
	for file in DirAccess.get_files_at(folder):
		if not file.ends_with(".import"):
			continue
		var source := folder.path_join(file.trim_suffix(".import"))
		var imported := _imported_file(source)
		if imported.ends_with(extension) and FileAccess.file_exists(imported):
			out[imported] = source


static func _imported_file(source: String) -> String:
	var config := ConfigFile.new()
	return str(config.get_value("remap", "path", "")) if config.load(source + ".import") == OK else ""


## What an exported `.import` keeps: where the imported file is.
static func _remap(source: String) -> PackedByteArray:
	var config := ConfigFile.new()
	config.load(source + ".import")
	for section in config.get_sections():
		if section != "remap":
			config.erase_section(section)
	return config.encode_to_text().to_utf8_buffer()


static func _is_in(path: String, places: Array) -> bool:
	return places.any(func(place: String) -> bool: return path == place or place.ends_with("/") and path.begins_with(place))
