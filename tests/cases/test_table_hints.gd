extends TestCase

## The table explains itself during the first deals: first-time hints (once per device), buttons
## that say what goes on the table, an instruction line for both answers to a claim.

const PATH := "user://test_seen_hints.cfg"


func _view(phase: String, actor: int, extra: Dictionary = {}) -> TableView:
	var deal := {"phase": phase, "actor": actor, "last": 3, "claim": 11}
	deal.merge(extra, true)
	var view := TableView.new()
	view.set_view({"kind": "public", "phase": "playing", "me": 0, "deal": deal,
		"seats": [{"name": "Я"}, {"name": "Ира"}, {"name": "Макс"}, {"name": "Маша"}]})
	return view


func _clean() -> void:
	if FileAccess.file_exists(PATH):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(PATH))


func test_hints_follow_the_turn_and_are_remembered() -> void:
	_clean()
	var hints := TableHints.new(PATH)
	expect_eq(hints.for_view(_view("reply", 2)), "goal", "the goal comes first, even on someone else's turn")
	hints.mark_seen("goal")
	expect_eq(hints.for_view(_view("reply", 2)), "", "nothing to explain while others play")
	expect_eq(hints.for_view(_view("open", 0)), "open", "my opening turn")
	expect_eq(hints.for_view(_view("reply", 0)), "reply", "my answer to a claim")
	expect_eq(hints.for_view(_view("reply", 0, {"mandatory": true})), "mandatory", "last cards: check only")
	hints.mark_seen("open")
	expect_eq(TableHints.new(PATH).for_view(_view("open", 0)), "", "seen hints survive a restart")
	var lesson := _view("open", 0)
	lesson.data["kind"] = "lesson"
	expect_eq(TableHints.new("").for_view(lesson), "", "the lesson has its own guide")
	expect_eq(TableHints.values(_view("reply", 0)), {"name": "Маша", "claim": "короли"}, "who claimed and what")
	_clean()


func test_card_wording() -> void:
	expect_eq(Cards.plural_nominative(11), "короли", "plural of a rank")
	expect_eq([Cards.opened_text(5), Cards.opened_text(11)], ["открыта семёрка", "открыт король"], "participle agrees with the rank")
	var texts: TableHintTexts = load("res://src/game/scenes/table/table_hint_texts.tres")
	for id in ["goal", "open", "reply", "mandatory", "verdict", "four", "last_cards"]:
		expect(not texts.text(id).is_empty(), "text for hint " + id)
	expect(texts.text("reply", {"name": "Маша", "claim": "короли"}).begins_with("Маша говорит, что это короли"), "placeholders filled")


func test_table_shows_hints_and_speaking_buttons() -> void:
	var viewport := SubViewport.new()
	viewport.size = Vector2i(720, 1280)
	tree.root.add_child(viewport)
	var scene: Node = load("res://src/game/scenes/table/table.tscn").instantiate()
	# Hints may be switched off in the shipped texts; this case checks them switched on.
	var texts := (scene.hint_texts as TableHintTexts).duplicate() as TableHintTexts
	texts.enabled = true
	scene.hint_texts = texts
	viewport.add_child(scene)
	scene.initialize(scene._default_data())
	for i in 3:
		await tree.process_frame
	var hint: TableHint = scene.hint_panel
	expect(hint.visible, "a newcomer sees a hint at once")
	expect_eq(hint.hint_id, "goal", "the goal of the game first")
	hint.ok_button.pressed.emit()
	expect_eq(hint.hint_id, "reply", "«Понятно» moves on to what my turn asks")
	expect(hint.text_label.text.begins_with("Маша говорит, что это короли"), "the hint names the claimant and the claim")
	expect_eq(scene.turn_plate.tooltip_text, "Не верите — нажмите на карту. Верите — переводите", "both answers in one line")
	var cards: Array = scene.table_view.data["hand"].slice(0, 2)
	scene.hand.ev_selection_changed.emit(cards)
	expect_eq(scene.transfer_button.tooltip_text, "Перевести: два короля", "the button says what goes on the table")
	expect_eq(scene.transfer_badge.text, "2", "the button counts the chosen cards")
	expect_eq(scene.turn_plate.tooltip_text, "Переведите выбранные карты как короли", "the line follows the selection")
	hint.ok_button.pressed.emit()
	expect(not hint.visible or hint.hint_id.is_empty(), "the last hint goes away")
	scene.deinit()
	viewport.queue_free()
	await tree.process_frame


func test_switched_off_hints_stay_hidden() -> void:
	var viewport := SubViewport.new()
	viewport.size = Vector2i(720, 1280)
	tree.root.add_child(viewport)
	var scene: Node = load("res://src/game/scenes/table/table.tscn").instantiate()
	var texts := (scene.hint_texts as TableHintTexts).duplicate() as TableHintTexts
	texts.enabled = false
	scene.hint_texts = texts
	viewport.add_child(scene)
	scene.initialize(scene._default_data())
	for i in 3:
		await tree.process_frame
	expect(not scene.hint_panel.visible, "no hint when the flag is off")
	expect_eq(scene.turn_plate.tooltip_text, "Не верите — нажмите на карту. Верите — переводите", "the turn plate still explains the turn")
	scene.deinit()
	viewport.queue_free()
	await tree.process_frame
