class_name Bench
extends BoxContainer

## The players who did not reach the final of a tournament: small muted portraits on the free cloth, so the
## four of the final sit as at a table of four. A tap opens the club card as on a big portrait.

signal ev_seat_pressed(seat: int)

@export var seat_scene: PackedScene


## `players` = their seat dictionaries of the view; the same ones again keep their nodes.
func setup(players: Array) -> void:
	while get_child_count() > players.size():
		var last := get_child(-1)
		remove_child(last)
		last.queue_free()
	while get_child_count() < players.size():
		var node := seat_scene.instantiate() as BenchSeat
		add_child(node)
		node.pressed.connect(func() -> void: ev_seat_pressed.emit(node.seat))
	for i in players.size():
		(get_child(i) as BenchSeat).setup(players[i])
	visible = not players.is_empty()
	reset_size()


## The small portrait of `seat` on screen; empty = not on the bench.
func face_rect(seat: int) -> Rect2:
	for node: BenchSeat in get_children():
		if node.seat == seat and is_visible_in_tree():
			return node.portrait.get_global_rect()
	return Rect2()
