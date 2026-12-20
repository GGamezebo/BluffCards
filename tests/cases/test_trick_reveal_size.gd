extends TestCase

## The checked card is as big as its neighbours in the packet from the first frame, through the turn
## (only its width squeezes) and after it, until it flies off. The face scene's own minimum size
## (84×120) must not swell it on a small cloth.

const BOARDS: Array[Vector2] = [Vector2(300, 300), Vector2(380, 420), Vector2(700, 620)]


func test_remote_pick_pauses_closed_in_the_fan() -> void:
	var trick := load("res://src/game/scenes/table/trick_view.tscn").instantiate() as TrickView
	tree.root.add_child(trick)
	trick.size = BOARDS[1]
	var view := TableView.new()
	view.data = {"deal": {"phase": "reply", "packet": 5, "pile": 5, "claim": 3}}
	trick.render(view, false)
	await tree.process_frame
	var tween := trick._show_reveal({"pick": 2, "card": 21, "count": 5}, -1, true)
	tween.pause()
	var start := trick.reveal_slot.position
	tween.custom_step(trick.draw_sec + trick.suspense_sec * 0.25)
	var held := trick.reveal_slot.position
	expect(held.y < start.y, "the chosen card lifts")
	tween.custom_step(trick.suspense_sec * 0.5)
	expect(trick.reveal_slot.position.is_equal_approx(held), "the card pauses before turning")
	expect(trick.reveal_back.visible and not trick.reveal_card.visible, "the face stays hidden during the pause")
	expect(trick.reveal_slot.scale.is_equal_approx(Vector2.ONE), "the selected card stays full width")
	expect(trick.flip_light.tint().is_equal_approx(Color.WHITE), "the pause reveals no outcome")
	for i in 5:
		expect_eq(trick.backs.get_child(i).visible, i != 2, "only the checked slot leaves the fan")
	tween.custom_step(trick.flip_sec)
	expect(trick.reveal_card.visible and trick.reveal_card.card == 21, "the server card opens")
	trick.queue_free()
	await tree.process_frame


func test_opened_card_keeps_the_size_of_its_neighbours() -> void:
	for board in BOARDS:
		var holder := Control.new()
		holder.size = board
		tree.root.add_child(holder)
		var trick := load("res://src/game/scenes/table/trick_view.tscn").instantiate() as TrickView
		trick.custom_minimum_size = Vector2.ZERO
		holder.add_child(trick)
		trick.size = board
		var view := TableView.new()
		view.data = {"deal": {"phase": "reveal", "packet": 4, "pile": 8, "claim": 3,
			"reveal": {"card": 21, "truth": false, "checker": 0, "loser": 1, "count": 4, "rank": 3, "pick": 1}}}
		trick.render(view, false)
		await tree.process_frame
		var what := str(board)
		var neighbour: Control = trick.backs.get_child(0)
		var want := neighbour.size * neighbour.scale
		expect(trick.reveal_slot.visible, what + ": the opened card is shown")
		for t in [0.0, 0.2, 0.5, 0.8, 1.0]:
			trick._pose_flip(t)
			var card := trick.reveal_card
			var tall: float = card.size.y * trick.reveal_slot.scale.y
			expect(absf(tall - want.y) < 0.5, "%s, t=%.1f: card height %.1f, neighbours %.1f" % [what, t, tall, want.y])
			expect(card.size.x <= want.x + 0.5, "%s, t=%.1f: card is not wider than neighbours (%.1f > %.1f)" % [what, t, card.size.x, want.x])
			expect(trick.reveal_slot.scale.x <= 1.0 + 0.001, what + ": the turn only squeezes the width")
		expect(absf(trick.reveal_card.size.x - want.x) < 0.5, "%s: face width %.1f, neighbours %.1f" % [what, trick.reveal_card.size.x, want.x])
		var paper := trick.reveal_card.paper
		var closed := neighbour.get_node("Body/ClaimFace") as TextureRect
		var opened_size := paper.size * paper.get_global_transform().get_scale()
		var closed_size := closed.size * closed.get_global_transform().get_scale()
		expect(paper.texture == closed.texture and opened_size.distance_to(closed_size) < 0.1, what + ": identical paper at rest")
		var rank := trick.reveal_card.rank_label
		var claim := (neighbour as CardBack).claim_index()
		var font := rank.get_theme_font_size("font_size") * rank.get_global_transform().get_scale().y
		var claimed := claim.get_theme_font_size("font_size") * claim.get_global_transform().get_scale().y
		expect(absf(font - claimed) < 0.1, what + ": same printed rank size on both sides")
		var suit := trick.reveal_card.corner_suit
		var line := Rect2(rank.position, rank.size * rank.scale)
		expect(suit.position.y >= line.position.y + font * 1.25, what + ": suit clears the rank")
		expect(absf(suit.get_rect().get_center().x - line.get_center().x) < 0.1, what + ": suit centred under rank")
		holder.queue_free()
		await tree.process_frame
