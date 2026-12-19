extends TestCase

## The checked card is as big as its neighbours in the packet from the first frame, through the turn
## (only its width squeezes) and after it, until it flies off. The face scene's own minimum size
## (84×120) must not swell it on a small cloth.

const BOARDS: Array[Vector2] = [Vector2(300, 300), Vector2(380, 420), Vector2(700, 620)]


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
		holder.queue_free()
		await tree.process_frame
