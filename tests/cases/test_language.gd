extends TestCase

## The two languages: every text of the game has its English, the pieces put into texts match, the
## device picks the language once, the switch in the settings changes and keeps it.

const PATH := "user://test_language.cfg"
## Said in its own language everywhere.
const NATIVE: Array[String] = ["Русский"]


func _files(dir: String, out: PackedStringArray) -> void:
	for name in DirAccess.get_files_at(dir):
		if name.get_extension() in ["gd", "tscn", "tres"] and not name.contains("demo"):
			out.append(dir.path_join(name))
	for name in DirAccess.get_directories_at(dir):
		if name != "dev":
			_files(dir.path_join(name), out)


## Russian texts of the sources: text → file.
func _texts() -> Dictionary:
	var out := {}
	var files: PackedStringArray = []
	_files("res://src", files)
	var literal := RegEx.create_from_string("\"((?:[^\"\\\\]|\\\\.)*)\"")
	var comment := RegEx.create_from_string("(?m)^\\s*#.*$")
	var russian := RegEx.create_from_string("[А-Яа-яЁё]")
	for path in files:
		var source := FileAccess.get_file_as_string(path)
		if path.ends_with(".gd"):
			source = comment.sub(source, "", true)
		for found in literal.search_all(source):
			var text := found.get_string(1)
			if russian.search(text) != null:
				out[text.c_unescape()] = path
	return out


func _pieces(text: String) -> Array:
	return RegEx.create_from_string("%[ds%]|\\{\\w+\\}").search_all(text).map(func(m: RegExMatch) -> String: return m.get_string())


func test_every_text_has_english() -> void:
	TranslationServer.set_locale("en")
	var texts := _texts()
	expect(texts.size() > 800, "the texts are found (%d)" % texts.size())
	for text: String in texts:
		if text in NATIVE:
			continue
		var english := String(TranslationServer.translate(text))
		expect(english != text, "no English in assets/i18n/en.po: «%s» (%s)" % [text, texts[text]])
		expect_eq(_pieces(english), _pieces(text), "the pieces of «%s»" % text)
	TranslationServer.set_locale("ru")


func test_numbers_and_ranks_in_english() -> void:
	TranslationServer.set_locale("en")
	expect_eq(Cards.claim_text(11, 1), "One king", "one")
	expect_eq(Cards.claim_text(11, 3), "Three kings", "three")
	expect_eq(Cards.claim_text(4, 7), "7 sixes", "many")
	expect_eq(Cards.shout(12, 2), "Aces!", "shout")
	expect_eq(Cards.label(9), "J", "jack")
	expect_eq(Cards.players_word(1) + " " + Cards.players_word(6), "1 player 6 players", "players")
	expect_eq(Cards.chips(12345), "12,345", "thousands")
	expect_eq(Cards.chips_short(4_800_000), "4.8 M", "millions")
	expect_eq(Cards.counted(1204, ["фишка", "фишки", "фишек"]), "1,204 chips", "chips")
	expect_eq(Cards.shares_text([55, 30]), "#1: 55%, #2: 30%", "shares")
	expect_eq(TableView.company_title("Стол · Хитрый Лис"), "Table · Sly Fox", "a room of a host")
	TranslationServer.set_locale("ru")
	expect_eq(Cards.claim_text(11, 3), "Три короля", "Russian is back")


func test_device_picks_once() -> void:
	DirAccess.remove_absolute(ProjectSettings.globalize_path(PATH))
	var language := LanguageChoice.new()
	language.codes = PackedStringArray(["ru", "en"])
	language.save_path = PATH
	expect_eq(language.for_device("ru"), "ru", "a Russian device")
	for device in ["en", "de", "uk", "zh", ""]:
		expect_eq(language.for_device(device), "en", "device «%s»" % device)
	language.ensure_loaded()
	expect_eq(language.current(), language.for_device(OS.get_locale_language()), "the first start")
	expect(FileAccess.file_exists(PATH), "kept at once")
	for code in ["en", "ru"]:
		language.select(code)
		TranslationServer.set_locale("ru" if code == "en" else "en")
		var again := language.duplicate() as LanguageChoice
		again.ensure_loaded()
		expect_eq(again.current(), code, "the next start")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(PATH))
	TranslationServer.set_locale("ru")


func test_switch_in_settings() -> void:
	var lobby: Node = load("res://src/game/scenes/lobby/lobby.tscn").instantiate()
	tree.root.add_child(lobby)
	var dialog: SettingsDialog = lobby.settings_dialog
	var kept := dialog.language.save_path
	dialog.language.save_path = PATH
	lobby.initialize(lobby._default_data())
	await tree.process_frame
	lobby.settings_button.pressed.emit()
	expect_eq(dialog.language_switch.selected, 0, "Russian is chosen")
	dialog.language_switch.ev_selected.emit(1)
	await tree.process_frame
	expect_eq(TranslationServer.get_locale(), "en", "English at once")
	expect_eq(dialog.title_label.atr(dialog.title_label.text), "Settings", "the open dialog too")
	dialog.language.select("ru")
	dialog.language.save_path = kept
	DirAccess.remove_absolute(ProjectSettings.globalize_path(PATH))
	lobby.deinit()
	lobby.queue_free()
	await tree.process_frame


func test_long_word_gets_smaller_letters() -> void:
	var label := FitLabel.new()
	label.text = "Турниры"
	label.size = Vector2(400, 40)
	tree.root.add_child(label)
	await tree.process_frame
	var full := label.get_theme_font_size(&"font_size")
	label.size.x = label.get_theme_font(&"font").get_string_size(label.text, HORIZONTAL_ALIGNMENT_LEFT, -1, full).x * 0.8
	await tree.process_frame
	expect(label.get_theme_font_size(&"font_size") < full, "smaller in a narrow place")
	label.size.x = 400
	await tree.process_frame
	expect_eq(label.get_theme_font_size(&"font_size"), full, "the size of the theme is back")
	label.queue_free()
