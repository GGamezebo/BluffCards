extends TestCase

## Reactions: the free set (8 phrases, 8 emotions, 5 throws) for everybody, the earned ones only for their owner, the
## numbers of the protocol as on the server.

const FREE := {"phrase": 8, "emoji": 8, "throw": 5}


func _reactions() -> ReactionSet:
	return load("res://src/common/reactions/reaction_set.tres") as ReactionSet


func _profile(items: Array) -> PlayerProfile:
	var profile := PlayerProfile.new()
	profile.apply({"user_id": "me", "level": 10, "level_items": items})
	return profile


func test_reaction_set() -> void:
	var reactions := _reactions()
	expect_eq([MatchOps.PHRASES.size(), MatchOps.EMOJI_COUNT, MatchOps.THROW_COUNT], [8, 8, 5], "the free set stays")
	expect_eq(reactions.text("phrase", 4), "Блефуешь!", "phrase id 4")
	expect(reactions.icon("emoji", 2) != null, "emoji icon")
	expect(reactions.icon("throw", 0) != null, "throw icon")
	expect(reactions.icon("phrase", 0) == null, "phrases have no icon")
	expect(reactions.icon("emoji", 99) == null, "out of range")
	for i in MatchOps.PHRASES.size():
		expect_eq(reactions.phrases[i], MatchOps.PHRASES[i], "phrase %d matches MatchOps" % i)


func test_rewards_go_after_the_free_ones() -> void:
	var reactions := _reactions()
	var server := FileAccess.get_file_as_string("res://server/ts/src/rewards.ts")
	for key: String in reactions.rewards:
		expect(ReactionUsage.id_of(key) >= FREE[ReactionUsage.kind_of(key)], key + " stands after the free ones")
		expect(reactions.has_key(key), key + " can be drawn")
		expect(server.contains("'%s': '%s'" % [key, reactions.rewards[key]]), key + " has the same number on the server")
	for kind: String in FREE:
		expect_eq(reactions.count(kind), FREE[kind] + (33 if kind == "emoji" else 34), "earned reactions " + kind)
	expect_eq([reactions.id_of_reward("emoji:wink"), reactions.id_of_reward("emoji:none")], [8, -1], "from a reward to its number")
	expect_eq(reactions.text("phrase", 8), "Твой ход!", "the phrase")
	expect(reactions.medals.has(8) and reactions.icon("emoji", 8) != null, "the wink is alive and has a sign")
	expect(reactions.throw_look(5).topping != null and reactions.throw_look(5).stamp != null, "the cake leaves cream and a cherry")


func test_only_the_owner_may_send() -> void:
	var reactions := _reactions()
	var none := _profile([])
	var owner := _profile([{"level": 7, "kind": "emoji", "id": "wink"}])
	for kind: String in FREE:
		expect_eq(reactions.open_ids(kind, none.owns), range(FREE[kind]), "everybody has the free " + kind)
		expect_eq(reactions.open_ids(kind, Callable()), range(FREE[kind]), "nobody known: the free " + kind)
	expect(not reactions.is_open("emoji:8", none.owns), "a level alone opens nothing")
	expect(reactions.is_open("emoji:8", owner.owns) and not reactions.is_open("throw:5", owner.owns), "exactly what is owned")
	expect(not reactions.is_open("emoji:99", owner.owns), "an unknown number")
	owner.apply({"user_id": "other", "level": 10})
	expect(not reactions.is_open("emoji:8", owner.owns), "another account has nothing of it")


func test_frequent_ones_belong_to_the_account() -> void:
	var usage := ReactionUsage.new()
	usage.save_path = "user://test_reaction_owner.cfg"
	DirAccess.remove_absolute(ProjectSettings.globalize_path(usage.save_path))
	for i in 3:
		usage.record("emoji", 8)
		usage.record("phrase", 8)
	var reactions := _reactions()
	var owner := _profile([{"level": 7, "kind": "emoji", "id": "wink"}, {"level": 3, "kind": "phrase", "id": "your_move"}])
	var stranger := _profile([])
	var top := func(profile: PlayerProfile) -> Array:
		var known := func(key: String) -> bool: return reactions.is_open(key, profile.owns)
		return [usage.top_icons(known), usage.top_phrases(known)]
	expect_eq([top.call(owner)[0][0], top.call(owner)[1][0]], ["emoji:8", "phrase:8"], "the owner finds them first")
	expect(not "emoji:8" in top.call(stranger)[0] and not "phrase:8" in top.call(stranger)[1], "another account on this device does not")
	expect_eq([top.call(stranger)[0].size(), top.call(stranger)[1].size()], [usage.icon_slots, usage.phrase_slots], "and has no holes")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(usage.save_path))


func test_level_reaction_previews_and_categories() -> void:
	var reactions := _reactions()
	var rewards := load("res://src/common/rewards/reward_set.tres") as RewardSet
	for value: String in reactions.rewards.values():
		if value in ["throw:star", "phrase:bravo"]:
			continue
		var kind := value.get_slice(":", 0)
		var key := value.get_slice(":", 1)
		var look := rewards.look_of(kind)
		var id := reactions.id_of_reward(value)
		expect(look.picture(key) != null and not look.words(key).is_empty(), value + " has a path card")
		if kind == "phrase":
			expect_eq(look.words(key), reactions.text(kind, id), value + " matches its bubble")
		else:
			expect_eq(look.picture(key), reactions.icon(kind, id), value + " matches its chip")
	for id in [1, 3]:
		var gift := reactions.throw_look(id)
		expect(gift.gift and gift.stamp == null and gift.spin_turns == 0.0, "rose and beer stay whole")
	for id in [0, 2, 5]:
		expect_eq(reactions.throw_look(id).category, ThrowLook.Category.NEGATIVE, "teasing throw")
	for id in [1, 3, 4, 6]:
		expect_eq(reactions.throw_look(id).category, ThrowLook.Category.POSITIVE, "friendly throw")
