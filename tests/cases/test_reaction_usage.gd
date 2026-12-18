extends TestCase

## «Частые» reactions: defaults on the first run, what the player uses rises, old habits fade, icons and
## phrases rank apart, the usage survives a restart.

const PATH := "user://test_reaction_usage.cfg"


func _fresh() -> ReactionUsage:
	DirAccess.remove_absolute(ProjectSettings.globalize_path(PATH))
	var usage := ReactionUsage.new()
	usage.save_path = PATH
	return usage


func _list(keys: PackedStringArray) -> Array[String]:
	var out: Array[String] = []
	out.assign(keys)
	return out


func _cleanup() -> void:
	DirAccess.remove_absolute(ProjectSettings.globalize_path(PATH))


func test_first_run_shows_defaults() -> void:
	var usage := _fresh()
	expect_eq(usage.top_icons(), _list(usage.default_icons), "first run: default icons in order")
	expect_eq(usage.top_phrases(), _list(usage.default_phrases), "first run: default phrases in order")
	expect_eq(usage.top_icons().size(), 6, "six icon places")
	expect_eq(usage.top_phrases().size(), 4, "four phrase places")
	_cleanup()


func test_used_reaction_enters_and_leads() -> void:
	var usage := _fresh()
	for i in 3:
		usage.record("emoji", 2)
	var icons := usage.top_icons()
	expect_eq(icons[0], "emoji:2", "three sends of 😱 put it first")
	expect_eq(icons.size(), 6, "still six places")
	expect(not icons.has("emoji:3"), "the last default gives way")
	expect_eq(usage.top_phrases(), _list(usage.default_phrases), "phrases untouched by an emotion")
	_cleanup()


func test_groups_rank_apart() -> void:
	var usage := _fresh()
	usage.record("phrase", 5)
	usage.record("throw", 3)
	expect_eq(usage.top_phrases()[0], "phrase:5", "a used phrase leads the phrases")
	expect(not usage.top_icons().has("phrase:5"), "phrases never take icon places")
	expect_eq(usage.top_icons()[0], "throw:3", "a used throw counts as an icon")
	_cleanup()


func test_new_habit_overtakes_old() -> void:
	var usage := _fresh()
	for i in 6:
		usage.record("emoji", 5)
	for i in 8:
		usage.record("emoji", 2)
	expect_eq(usage.top_icons()[0], "emoji:2", "a fresh habit beats an old one")
	expect(usage.score("emoji", 5) < usage.score("emoji", 2), "the old score has faded")
	_cleanup()


func test_slots_cap_the_row() -> void:
	var usage := _fresh()
	for id in 8:
		usage.record("emoji", id)
	for id in 5:
		usage.record("throw", id)
	expect_eq(usage.top_icons().size(), usage.icon_slots, "never more than the icon places")
	expect_eq(usage.top_icons()[0], "throw:4", "the latest use leads among single uses")
	_cleanup()


func test_survives_restart() -> void:
	var usage := _fresh()
	usage.record("emoji", 2)
	usage.record("emoji", 2)
	usage.record("phrase", 6)
	var again := ReactionUsage.new()
	again.save_path = PATH
	expect_eq(again.top_icons()[0], "emoji:2", "icons come back from the device")
	expect_eq(again.top_phrases()[0], "phrase:6", "phrases come back from the device")
	expect(is_equal_approx(again.score("emoji", 2), usage.score("emoji", 2)), "scores come back exactly")
	_cleanup()


func test_broken_file_is_ignored() -> void:
	_fresh()
	var config := ConfigFile.new()
	config.set_value("usage", "scores", {"emoji:2": "x", 5: 1.0, "phrase:1": -3.0, "emoji:7": 2.0})
	config.save(PATH)
	var usage := ReactionUsage.new()
	usage.save_path = PATH
	expect_eq(usage.top_icons()[0], "emoji:7", "valid scores load")
	expect_eq(usage.score("emoji", 2), 0.0, "a non-number is dropped")
	expect_eq(usage.top_phrases(), _list(usage.default_phrases), "a negative score is dropped")
	_cleanup()


func test_shared_resource_has_defaults() -> void:
	var usage := load("res://src/game/scenes/table/reaction_usage.tres") as ReactionUsage
	expect(usage != null, "the table's usage resource loads")
	expect_eq(usage.save_path, "user://reactions.cfg", "kept in user://reactions.cfg")
	for k in usage.default_icons:
		expect(ReactionUsage.kind_of(k) in ["emoji", "throw"], "default icon %s is an emotion or a throw" % k)
	for k in usage.default_phrases:
		expect_eq(ReactionUsage.kind_of(k), "phrase", "default phrase %s is a phrase" % k)


func test_unknown_keys_give_way_to_defaults() -> void:
	var usage := _fresh()
	usage.record("emoji", 42)
	usage.record("phrase", 30)
	var known := func(k: String) -> bool: return ReactionUsage.id_of(k) < 8
	expect(not usage.top_icons(known).has("emoji:42"), "a removed emotion is skipped")
	expect_eq(usage.top_icons(known).size(), usage.icon_slots, "defaults fill its place")
	expect(not usage.top_phrases(known).has("phrase:30"), "a removed phrase is skipped")
	_cleanup()
