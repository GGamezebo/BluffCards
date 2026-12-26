class_name GamesWindow
extends Control

## «Игры»: the player's last games from the server, newest first. A finished one opens its result,
## a running one lets the player back in: to the seat that still waits, or to watch once nothing was
## left to do there. A result not opened yet has a gold dot and keeps its place
## secret. A game left early (or surrendered) stays locked until its result.

signal ev_refresh
## A running game: join its table.
signal ev_open(match_id: String)
## A finished game: open its result.
signal ev_result(record: GameRecord)

@export var list: VBoxContainer
@export var tile_scene: PackedScene
@export var empty_label: Label

var _records: Array[GameRecord] = []
var _tiles: Array[Tile] = []


func on_window_enter() -> void:
	ev_refresh.emit()


## `games` as RPC bc_games sends them. Rows are reused, so a refresh never moves the scroll.
func setup(games: Array) -> void:
	while _tiles.size() > games.size():
		var spare: Tile = _tiles.pop_back()
		list.remove_child(spare)
		spare.queue_free()
	_records.clear()
	for i in games.size():
		_records.append(GameRecord.new(games[i]))
		if i == _tiles.size():
			var tile := tile_scene.instantiate() as Tile
			list.add_child(tile)
			tile.pressed.connect(_on_pressed.bind(i))
			_tiles.append(tile)
		_show(i)
	empty_label.visible = games.is_empty()


func _show(index: int) -> void:
	var record := _records[index]
	var tile := _tiles[index]
	tile.setup(record.match_id(), record.title(), record.subtitle(), record.badge(), record.is_running())
	tile.marked = record.is_unseen()
	tile.disabled = record.is_locked()


func _on_pressed(index: int) -> void:
	var record := _records[index]
	if record.is_running():
		ev_open.emit(record.match_id())
		return
	ev_result.emit(record)
	# Opened: the row says so at once, the server hears it from the result screen.
	record.data["seen"] = true
	_show(index)
