extends SceneTree

## Club room review (plan .claude/plans/club-table): godot --path . --script res://tests/e2e/club_table_review.gd
## Tables of 4 and 6 players on the demo view at phone, tablet and PC sizes, each in the states the
## plan asks to check → build/club-table-review/after/<state>-<players>p-<w>x<h>.png (~1 min, opens a
## window; no server). Optional `-- --out=<dir>` writes elsewhere; `-- --classic` keeps every table on
## the old city band layout (the «before» look of the same states); `-- --sizes=390x844,1920x1080`
## replaces the window sizes; `-- --states=base,count9` shoots only those states.
##   base     demo deal: my turn with the timer, the claimant's bubble («Короли!»)
##   mandatory check only: the packet is available, the hand has no action light
##   reply_selected two cards selected for a transfer; checking remains available
##   pending  a check sent, awaiting the server; both action lights are off
##   edge     the right end opponent acts (timer arch), a long reaction bubble on the left end seat
##   pick     my opening turn: the rank picker
##   choose   cards chosen and a rank claimed: the gold action button
##   flight   the left end opponent's packet in the air (0.25 s after the event)
##   reveal   a check opened: the card face up beside the claim in the bubble
##   big      39 cards in hand (stacks) and a 30-card pile
##   packet6, packet13, packet39  a last packet of that many cards over a pile of 4: same card size,
##            closer and in more rows
##   count0   empty deck, a pile of 1 (the packet only)
##   count9   deck 9, pile 9 (one digit)
##   count10  deck 10, pile 10 (two digits)
##   take     the checked pile flying to the loser (0.3 s after the event)
##   stack-<s> the old packet stacking onto the pile while a new one lands, at s seconds (its count
##            ticks up card by card: 8 → 9 → 10 → 11)
const SIZES: Array[Vector2i] = [Vector2i(390, 844), Vector2i(768, 1024), Vector2i(1280, 800)]
const PLAYERS: Array[int] = [4, 6]

var _out := "res://build/club-table-review/after"
var _classic := false
var _sizes: Array[Vector2i] = SIZES.duplicate()
var _only: PackedStringArray = []


func _initialize() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):
			_out = arg.trim_prefix("--out=")
		elif arg == "--classic":
			_classic = true
		elif arg.begins_with("--states="):
			_only = arg.trim_prefix("--states=").split(",")
		elif arg.begins_with("--sizes="):
			_sizes.clear()
			for item in arg.trim_prefix("--sizes=").split(","):
				var wh := item.split("x")
				_sizes.append(Vector2i(int(wh[0]), int(wh[1])))
	_run.call_deferred()


func _run() -> void:
	DirAccess.make_dir_recursive_absolute(_out)
	var demo: Dictionary = (load("res://src/game/scenes/table/demo_view.tres") as TableView).data
	for dimensions in _sizes:
		root.size = dimensions
		for players in PLAYERS:
			var view := _with_seats(demo, players)
			var tag := "%dp-%dx%d" % [players, dimensions.x, dimensions.y]
			var left := 1
			var right := players - 1
			await _state(view, tag, "base", func(_t: Node) -> void: pass)
			var mandatory := view.duplicate(true)
			mandatory["deal"]["mandatory"] = true
			await _state(mandatory, tag, "mandatory", func(_t: Node) -> void: pass)
			await _state(view, tag, "reply_selected", func(t: Node) -> void:
				t._selected.assign([view["hand"][0], view["hand"][1]])
				t._render())
			await _state(view, tag, "pending", func(t: Node) -> void:
				t._on_pick(0))
			var edge := view.duplicate(true)
			edge["deal"]["actor"] = right
			edge["deal"]["last"] = right - 1
			await _state(edge, tag, "edge", func(t: Node) -> void:
				t._show_bubble(left, "Проверяй, не бойся", null))
			var pick := view.duplicate(true)
			pick["deal"]["phase"] = "open"
			pick["deal"]["opener"] = 0
			pick["deal"]["pile"] = 0
			pick["deal"]["packet"] = 0
			pick["deal"]["packets"] = []
			pick["deal"]["claim"] = -1
			await _state(pick, tag, "pick", func(_t: Node) -> void: pass)
			await _state(pick, tag, "choose", func(t: Node) -> void:
				t._claim = 5
				var hand: Array = pick["hand"]
				t._selected.assign(hand.slice(0, 3))
				t._render())
			await _flight(view, tag, left)
			await _reveal(view, tag, right)
			var big := view.duplicate(true)
			big["hand"] = range(52).filter(func(id: int) -> bool: return Cards.suit_of(id) != 3)
			big["deal"]["pile"] = 30
			big["deal"]["packets"] = [5, 3, 3, 4, 2]
			await _state(big, tag, "big", func(_t: Node) -> void: pass)
			for packet in [6, 13, 39]:
				var thrown := view.duplicate(true)
				thrown["deal"]["packet"] = packet
				thrown["deal"]["pile"] = packet + 4
				thrown["deal"]["packets"] = [4, packet]
				thrown["deal"]["deck"] = 0
				await _state(thrown, tag, "packet%d" % packet, func(_t: Node) -> void: pass)
			for counts in [[0, 1, 1, []], [9, 9, 2, [3, 2, 2]], [10, 10, 3, [3, 2, 2]]]:
				var few := view.duplicate(true)
				few["deal"]["deck"] = counts[0]
				few["deal"]["pile"] = counts[1]
				few["deal"]["packet"] = counts[2]
				few["deal"]["packets"] = counts[3] + [counts[2]]
				await _state(few, tag, "count%d" % counts[0], func(_t: Node) -> void: pass)
			await _take(view, tag, right)
			await _stack(view, tag, left)
	quit()


func _with_seats(demo: Dictionary, count: int) -> Dictionary:
	var view: Dictionary = demo.duplicate(true)
	while view["seats"].size() < count:
		var seat: Dictionary = view["seats"][1].duplicate(true)
		seat["seat"] = view["seats"].size()
		seat["avatar"] = view["seats"].size() + 1
		seat["name"] = "Игрок %d" % (view["seats"].size() + 1)
		view["seats"].append(seat)
	return view


func _open(view: Dictionary) -> Node:
	var scene: Node = load("res://src/game/scenes/table/table.tscn").instantiate()
	scene.demo_view = TableView.new()
	scene.demo_view.data = view.duplicate(true)
	if _classic:
		scene.club_seat_counts = PackedInt32Array()
	root.add_child(scene)
	scene.initialize(scene._default_data())
	await create_timer(0.6).timeout
	return scene


func _close(scene: Node) -> void:
	scene.deinit()
	scene.queue_free()
	await process_frame


func _state(view: Dictionary, tag: String, state: String, prepare: Callable) -> void:
	if not _only.is_empty() and not _only.has(state):
		return
	var scene := await _open(view)
	prepare.call(scene)
	await create_timer(0.3).timeout
	await _shot("%s-%s" % [state, tag])
	await _close(scene)


func _flight(view: Dictionary, tag: String, seat: int) -> void:
	if not _only.is_empty() and not _only.has("flight"):
		return
	var start := view.duplicate(true)
	start["deal"]["actor"] = seat
	start["deal"]["last"] = 0
	var scene := await _open(start)
	var next := start.duplicate(true)
	next["seats"][seat]["cards"] = int(next["seats"][seat].get("cards", 5)) - 3
	next["deal"]["last"] = seat
	next["deal"]["actor"] = seat + 1
	next["deal"]["pile"] = int(next["deal"]["pile"]) + 3
	scene.match_events.ev_view.emit(next, [{"t": "play", "seat": seat, "count": 3, "rank": 11}, {"t": "turn", "seat": seat, "to": seat + 1}])
	await create_timer(0.25).timeout
	await _shot("flight-%s" % tag)
	await _close(scene)


func _reveal(view: Dictionary, tag: String, claimant: int) -> void:
	if not _only.is_empty() and not _only.has("reveal"):
		return
	var start := view.duplicate(true)
	start["deal"]["last"] = claimant
	start["deal"]["actor"] = 0
	var scene := await _open(start)
	var next := start.duplicate(true)
	next["deal"]["phase"] = "reveal"
	next["deal"]["reveal"] = {"card": 8, "truth": false, "checker": 0, "loser": claimant, "count": 11, "rank": 11}
	scene.match_events.ev_view.emit(next, [{"t": "reveal", "seat": 0, "card": 8, "truth": false, "loser": claimant, "count": 11, "rank": 11}])
	await create_timer(1.6).timeout
	await _shot("reveal-%s" % tag)
	await _close(scene)


func _shot(label: String) -> void:
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("%s/%s.png" % [_out, label])


## The checked pile leaves for the loser: the opened card and the packet first, then the pile.
func _take(view: Dictionary, tag: String, loser: int) -> void:
	if not _only.is_empty() and not _only.has("take"):
		return
	var start := view.duplicate(true)
	start["deal"]["last"] = loser
	start["deal"]["actor"] = 0
	start["deal"]["phase"] = "reveal"
	start["deal"]["reveal"] = {"card": 8, "truth": false, "checker": 0, "loser": loser, "count": 11, "rank": 11}
	var scene := await _open(start)
	var next := view.duplicate(true)
	next["deal"]["phase"] = "open"
	next["deal"]["pile"] = 0
	next["deal"]["packet"] = 0
	next["deal"]["packets"] = []
	next["deal"]["claim"] = -1
	next["deal"]["opener"] = loser
	next["seats"][loser]["cards"] = int(next["seats"][loser].get("cards", 5)) + 11
	scene.match_events.ev_view.emit(next, [{"t": "collect", "seat": loser, "count": 11}])
	await create_timer(0.3).timeout
	await _shot("take-%s" % tag)
	await _close(scene)


## The old packet stacks onto the pile card by card: frames through the landings.
func _stack(view: Dictionary, tag: String, seat: int) -> void:
	if not _only.is_empty() and not _only.has("stack"):
		return
	var start := view.duplicate(true)
	start["deal"]["actor"] = seat
	start["deal"]["last"] = 0
	var scene := await _open(start)
	var next := start.duplicate(true)
	next["seats"][seat]["cards"] = int(next["seats"][seat].get("cards", 5)) - 3
	next["deal"]["last"] = seat
	next["deal"]["actor"] = seat + 1
	next["deal"]["pile"] = int(next["deal"]["pile"]) + 3
	scene.match_events.ev_view.emit(next, [{"t": "play", "seat": seat, "count": 3, "rank": 11}])
	var at := 0.0
	for moment in [0.45, 0.6, 0.74, 0.88, 1.2]:
		await create_timer(moment - at).timeout
		at = moment
		await _shot("stack-%03d-%s" % [roundi(moment * 100.0), tag])
	await _close(scene)
