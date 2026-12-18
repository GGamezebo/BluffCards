extends TestCase

## Reaction ids map to the free set (8 phrases, 8 emotions, 5 throws) like the server ranges.


func test_reaction_set() -> void:
	var reactions := load("res://src/game/scenes/table/reaction_set.tres") as ReactionSet
	expect_eq(reactions.phrases.size(), 8, "eight phrases")
	expect_eq(reactions.emoji.size(), MatchOps.EMOJI_COUNT, "eight emotions")
	expect_eq(reactions.throw_looks.size(), MatchOps.THROW_COUNT, "five throws")
	expect_eq(reactions.text("phrase", 4), "Блефуешь!", "phrase id 4")
	expect(reactions.icon("emoji", 2) != null, "emoji icon")
	expect(reactions.icon("throw", 0) != null, "throw icon")
	expect(reactions.icon("phrase", 0) == null, "phrases have no icon")
	expect(reactions.icon("emoji", 99) == null, "out of range")
	for i in MatchOps.PHRASES.size():
		expect_eq(reactions.phrases[i], MatchOps.PHRASES[i], "phrase %d matches MatchOps" % i)
