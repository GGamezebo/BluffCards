extends TestCase

## New-player hints: level, wording and presentation on a live table.

const LessonCoach = preload("res://src/game/scenes/table/lesson_coach.gd")
const FULL := LessonCoach.Level.FULL
const SPARSE := LessonCoach.Level.SPARSE
const NONE := LessonCoach.Level.NONE


func test_first_reply_goal_then_hint_and_retirement() -> void:
	var table: Node = load("res://src/game/scenes/table/table.tscn").instantiate()
	tree.root.add_child(table)
	table.initialize(table._default_data())
	var data: Dictionary = table.demo_view.data.duplicate(true)
	data["completed_games"] = 0
	table._apply(data, [])
	expect_eq(table.title_label.text, LessonCoach.TEXT_GOAL, "first game starts with the goal even on my turn")
	var cue: Control = table.trick.get_node("LessonTaps")
	expect(cue.visible, "the packet invites a check")
	expect(cue.get_node("Hint").visible, "with its hint")
	expect_eq((cue.get_node("Hint/Text") as Label).text, "Нажми для проверки", "in the words of a real game")
	table._process(2.6)
	expect_eq(table.title_label.text, LessonCoach.TEXT_REPLY, "choice replaces the goal")
	table._selected.assign([data["hand"][0]])
	table._render_controls()
	expect(not cue.visible and table.transfer_button.visible, "selection moves the cue to transfer")
	table._selected.clear()
	data["completed_games"] = 1
	table._apply(data, [])
	expect(not cue.visible and table.title_label.text == LessonCoach.TEXT_REPLY, "second deal retains only the header")
	data["completed_games"] = 2
	table._apply(data, [])
	expect(not cue.visible and table.title_label.text == table._base_title, "regular title by the third game")
	table.deinit()
	table.queue_free()
	await tree.process_frame


func _data(completed: Variant, kind: String = "public", mode: String = "quick", me: int = 0) -> Dictionary:
	var data := {"kind": kind, "mode": mode, "me": me}
	if completed != null:
		data["completed_games"] = completed
	return data


func test_level_by_completed_games() -> void:
	expect_eq(LessonCoach.level_for(_data(0)), FULL, "first game: full hints")
	expect_eq(LessonCoach.level_for(_data(1)), SPARSE, "second game: sparse hints")
	expect_eq(LessonCoach.level_for(_data(2)), NONE, "third game: none")
	expect_eq(LessonCoach.level_for(_data(7)), NONE, "veteran: none")
	expect_eq(LessonCoach.level_for(_data(null)), NONE, "missing count: none")


func test_level_only_for_public_quick_players() -> void:
	expect_eq(LessonCoach.level_for(_data(0, "public", "series")), NONE, "tournament")
	expect_eq(LessonCoach.level_for(_data(0, "friends")), NONE, "friends room")
	expect_eq(LessonCoach.level_for(_data(0, "lesson")), NONE, "lesson")
	expect_eq(LessonCoach.level_for(_data(0, "public", "quick", -1)), NONE, "spectator")


func test_no_level_no_hint() -> void:
	var hint := LessonCoach.hint(NONE, {"deal_phase": "open", "my_turn": true})
	expect_eq(hint["text"], "", "no text")
	expect_eq(hint["focus"], LessonCoach.FOCUS_NONE, "no focus")


func test_full_opening_follows_selection() -> void:
	var ctx := {"deal_phase": "open", "my_turn": true, "selected": 0, "claim": -1, "moved": false}
	var hint := LessonCoach.hint(FULL, ctx)
	expect_eq(hint["text"], LessonCoach.TEXT_PICK_CARDS, "pick cards first")
	expect_eq(hint["focus"], LessonCoach.FOCUS_HAND, "the hand is the target")
	ctx["selected"] = 2
	hint = LessonCoach.hint(FULL, ctx)
	expect_eq(hint["text"], LessonCoach.TEXT_PICK_RANK, "then a rank")
	expect_eq(hint["focus"], LessonCoach.FOCUS_PICKER, "the picker is the target")
	ctx["claim"] = 5
	hint = LessonCoach.hint(FULL, ctx)
	expect_eq(hint["text"], LessonCoach.TEXT_DECLARE, "then declare")
	expect_eq(hint["focus"], LessonCoach.FOCUS_ACTION, "the action button is the target")
	ctx["selected"] = 0
	expect_eq(LessonCoach.hint(FULL, ctx)["text"], LessonCoach.TEXT_PICK_CARDS, "deselecting goes back to cards")


func test_goal_until_first_own_move() -> void:
	var waiting := {"deal_phase": "open", "my_turn": false, "moved": false}
	expect_eq(LessonCoach.hint(FULL, waiting)["text"], LessonCoach.TEXT_GOAL, "goal while waiting for the first turn")
	waiting["moved"] = true
	expect_eq(LessonCoach.hint(FULL, waiting)["text"], "", "no chatter once the player has moved")
	waiting["moved"] = false
	expect_eq(LessonCoach.hint(SPARSE, waiting)["text"], "", "the goal is for the first game only")


func test_reply_check_or_transfer() -> void:
	var ctx := {"deal_phase": "reply", "my_turn": true, "mandatory": false, "selected": 0}
	var hint := LessonCoach.hint(FULL, ctx)
	expect_eq(hint["text"], LessonCoach.TEXT_REPLY, "check or transfer")
	expect_eq(hint["focus"], LessonCoach.FOCUS_CHECK, "the packet is the target")
	ctx["selected"] = 1
	hint = LessonCoach.hint(FULL, ctx)
	expect_eq(hint["text"], LessonCoach.TEXT_TRANSFER, "chosen cards: transfer")
	expect_eq(hint["focus"], LessonCoach.FOCUS_ACTION, "the transfer button is the target")
	ctx["mandatory"] = true
	ctx["selected"] = 0
	expect_eq(LessonCoach.hint(FULL, ctx)["text"], LessonCoach.TEXT_FORCED, "forced check")


func test_sparse_keeps_only_important() -> void:
	var opening := {"deal_phase": "open", "my_turn": true, "selected": 0, "claim": -1}
	expect_eq(LessonCoach.hint(SPARSE, opening)["text"], "", "opening is not explained again")
	opening["selected"] = 3
	expect_eq(LessonCoach.hint(SPARSE, opening)["text"], "", "neither rank nor declare")
	var reply := {"deal_phase": "reply", "my_turn": true, "mandatory": false, "selected": 0}
	expect_eq(LessonCoach.hint(SPARSE, reply)["text"], LessonCoach.TEXT_REPLY, "the reply choice is important")
	reply["selected"] = 2
	expect_eq(LessonCoach.hint(SPARSE, reply)["text"], "", "transfer button speaks for itself")
	reply["mandatory"] = true
	expect_eq(LessonCoach.hint(SPARSE, reply)["text"], LessonCoach.TEXT_FORCED, "forced check is important")


func test_reveal_and_four() -> void:
	var reveal := {"deal_phase": "reveal", "my_turn": false}
	expect_eq(LessonCoach.hint(FULL, reveal)["text"], LessonCoach.TEXT_REVEAL, "reveal explained on the first game")
	expect_eq(LessonCoach.hint(SPARSE, reveal)["text"], "", "not on the second")
	var four := {"deal_phase": "open", "my_turn": false, "note": "four", "moved": true}
	expect_eq(LessonCoach.hint(FULL, four)["text"], LessonCoach.TEXT_FOUR, "four = minus (first game)")
	expect_eq(LessonCoach.hint(SPARSE, four)["text"], LessonCoach.TEXT_FOUR, "four = minus (second game)")
	expect_eq(LessonCoach.hint(NONE, four)["text"], "", "never for veterans")
