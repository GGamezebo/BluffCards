@tool
class_name GameDialog
extends ModalDialog

## Result of one of the last games: own outcome, then every player by place with the chips their
## place brought (rows = `line_scene`, a GamePlayerLine). A long list scrolls inside the panel.

## Highest share of the screen the player list may take; more rows scroll.
@export_range(0.2, 0.9) var max_list_share: float = 0.6
@export var scroll: ScrollContainer
@export var list: VBoxContainer
@export var line_scene: PackedScene


func open_game(record: GameRecord) -> void:
	for child in list.get_children():
		list.remove_child(child)
		child.queue_free()
	var mode := str(record.data.get("mode", ""))
	var paid := str(record.data.get("kind", "public")) == "public"
	for player in record.data.get("players", []):
		var line := line_scene.instantiate() as GamePlayerLine
		list.add_child(line)
		line.setup(player, mode, paid)
	scroll.scroll_vertical = 0
	scroll.custom_minimum_size.y = minf(list.get_combined_minimum_size().y, get_viewport_rect().size.y * max_list_share)
	open_dialog(record.title(), "%s\n%s" % [record.outcome(), GameRecord.when_text(int(record.data.get("started", 0)))])
