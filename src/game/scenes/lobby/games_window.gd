class_name GamesWindow
extends Control

## «Игры»: the player's last games from the server, newest first. A finished one opens its result,
## a running one lets the player back in: to the seat that still waits, or to watch once nothing was
## left to do there. A game left early (or surrendered) stays locked until its result.

signal ev_refresh
## A running game: join its table.
signal ev_open(match_id: String)
## A finished game: show who took which place.
signal ev_result(record: GameRecord)

@export var list: VBoxContainer
@export var tile_scene: PackedScene
@export var empty_label: Label


func on_window_enter() -> void:
	ev_refresh.emit()


## `games` as RPC bc_games sends them.
func setup(games: Array) -> void:
	for child in list.get_children():
		if child == empty_label:
			continue
		list.remove_child(child)
		child.queue_free()
	for game in games:
		var record := GameRecord.new(game)
		var tile := tile_scene.instantiate() as Tile
		list.add_child(tile)
		tile.setup(record.match_id(), record.title(), record.subtitle(), record.badge(), record.is_running())
		tile.disabled = record.is_locked()
		tile.pressed.connect(_on_pressed.bind(record))
	empty_label.visible = games.is_empty()


func _on_pressed(record: GameRecord) -> void:
	if record.is_running():
		ev_open.emit(record.match_id())
	else:
		ev_result.emit(record)
