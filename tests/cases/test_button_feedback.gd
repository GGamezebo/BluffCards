extends TestCase

## Main menu hover: a table card lights up under the mouse; the noir menu has no keyboard focus.


func _card() -> Node:
	var card: Node = load("res://src/game/scenes/lobby/club_table_card.tscn").instantiate()
	tree.root.add_child(card)
	await tree.process_frame
	return card


func test_hover_lights_card() -> void:
	var card := await _card()
	var feedback := card.get_node("Feedback") as ButtonFeedback
	var hit := card.get_node("Hit") as Button
	var lit := card.get_node("Hit/Box/Column/Foot/Row/Go/Lit") as CanvasItem
	expect(not feedback.is_lit() and not lit.visible, "card starts unlit")
	hit.mouse_entered.emit()
	expect(feedback.is_lit() and lit.visible, "hover lights the card and the gold arrow")
	hit.mouse_exited.emit()
	expect(not feedback.is_lit() and not lit.visible, "leaving the card puts it out")
	card.free()


func test_menu_buttons_take_no_focus() -> void:
	var card := await _card()
	expect_eq((card.get_node("Hit") as Button).focus_mode, Control.FOCUS_NONE, "table card never takes focus")
	card.free()
