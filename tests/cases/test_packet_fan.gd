extends TestCase

## A dense packet (39 cards in three rows) on a short 16:9 phone: the cards of the back rows lie under
## the rows in front, yet the last card of every row must show its whole rank corner (also the
## two-digit «10»). Card size is not touched (`test_table_scale.gd`); a dense fan may only raise and
## shrink the top rank label, so the glyph rows are taken from the label as it really stands.

## Short portrait phones and the real 720 × 1280 reference, in px (physical screen).
const SCREENS: Array[Vector2i] = [Vector2i(320, 568), Vector2i(360, 640), Vector2i(720, 1280)]
## Glyph rows inside the top rank label (its own px, unscaled): where the digits really are.
const GLYPH_BOX := Rect2(0.0, 7.0, 64.0, 54.0)
const CLAIMS: Array[int] = [11, 8]
const PACKET := 39


func test_every_row_of_a_dense_packet_shows_a_whole_rank_index() -> void:
	for screen in SCREENS:
		for players: int in [4, 6]:
			for claim in CLAIMS:
				var what := "%s, %d players, claim %s" % [screen, players, Cards.label(claim)]
				var view := _table_of(players)
				view["deal"]["packet"] = PACKET
				view["deal"]["pile"] = PACKET + 4
				view["deal"]["phase"] = "reply"
				view["deal"]["claim"] = claim
				var scene := await _open(screen, view)
				for i in 2:
					await tree.process_frame
				var cards := (scene.trick as TrickView).backs.get_children()
				expect_eq(cards.size(), PACKET, what + ": the whole packet lies on the cloth")
				var ends := _row_ends(cards)
				expect(ends.size() >= 2, what + ": a packet of %d lies in several rows (%d)" % [PACKET, ends.size()])
				for end in ends:
					expect(_index_clear(cards, end), what + ": the last card of the row ending at %d shows its whole rank" % end)
				_expect_inside(scene.trick, cards, what)
				scene.deinit()
				scene.get_parent().queue_free()
				await tree.process_frame


## An ordinary packet keeps the rank label as designed (it is only a dense, low fan that shrinks it).
func test_an_ordinary_packet_keeps_its_rank_label_whole() -> void:
	for packet in [3, 9]:
		var what := "packet of %d on 720x1280" % packet
		var view := _table_of(4)
		view["deal"]["packet"] = packet
		view["deal"]["pile"] = packet + 4
		view["deal"]["phase"] = "reply"
		view["deal"]["claim"] = CLAIMS[0]
		var scene := await _open(Vector2i(720, 1280), view)
		for i in 2:
			await tree.process_frame
		var cards := (scene.trick as TrickView).backs.get_children()
		expect_eq(cards.size(), packet, what + ": the whole packet lies on the cloth")
		for card in cards:
			expect(is_equal_approx((card as CardBack).claim_index().scale.x, 1.0), what + ": the rank label is not shrunk")
		scene.deinit()
		scene.get_parent().queue_free()
		await tree.process_frame


## Indices of the cards that end a row: the turn jumps back at the start of the next one.
func _row_ends(cards: Array) -> Array[int]:
	var ends: Array[int] = []
	for i in cards.size():
		if i == cards.size() - 1 or (cards[i + 1] as Control).rotation < (cards[i] as Control).rotation:
			ends.append(i)
	return ends


## No card drawn later (a row in front, a card on top) covers the glyph rows of card `index`'s top rank
## label, taken through the label's real transform (card tilt and scale, label scale and pivot).
func _index_clear(cards: Array, index: int) -> bool:
	var label := (cards[index] as CardBack).claim_index()
	var xform := label.get_global_transform()
	for fx in [0.0, 0.5, 1.0]:
		for fy in [0.0, 0.5, 1.0]:
			var spot := GLYPH_BOX.position + GLYPH_BOX.size * Vector2(fx, fy)
			var global := xform * spot
			for later in range(index + 1, cards.size()):
				var other := cards[later] as Control
				if Rect2(Vector2.ZERO, other.size).has_point(other.get_global_transform().affine_inverse() * global):
					return false
	return true


## The fan stays on the board: nothing is pushed over the hand below or past the sides.
func _expect_inside(trick: TrickView, cards: Array, what: String) -> void:
	var board := trick.backs.get_global_rect().grow(2.0)
	for card: Control in cards:
		var corners := [Vector2.ZERO, Vector2(card.size.x, 0.0), card.size, Vector2(0.0, card.size.y)]
		for corner: Vector2 in corners:
			var at := card.get_global_transform() * corner
			if at.y > board.end.y or at.y < board.position.y:
				expect(false, what + ": the fan stays within the board's height (%.1f outside %s)" % [at.y, board])
				return


func _table_of(players: int) -> Dictionary:
	var view: Dictionary = (load("res://src/game/scenes/table/demo_view.tres") as TableView).data.duplicate(true)
	while view["seats"].size() < players:
		var seat: Dictionary = view["seats"][1].duplicate(true)
		seat["seat"] = view["seats"].size()
		view["seats"].append(seat)
	while view["seats"].size() > players:
		view["seats"].pop_back()
	view["deal"]["last"] = 1
	return view


func _open(screen: Vector2i, view: Dictionary) -> Node:
	var viewport := SubViewport.new()
	viewport.size = screen
	# Match the project's canvas_items / expand scaling on physical phone screens.
	var scale := minf(screen.x / 720.0, screen.y / 1280.0)
	viewport.size_2d_override = Vector2i((Vector2(screen) / scale).round())
	viewport.size_2d_override_stretch = true
	tree.root.add_child(viewport)
	var scene: Node = load("res://src/game/scenes/table/table.tscn").instantiate()
	scene.demo_view = TableView.new()
	scene.demo_view.data = view.duplicate(true)
	viewport.add_child(scene)
	scene.initialize(scene._default_data())
	for i in 5:
		await tree.process_frame
	return scene
