@tool
class_name GameDialog
extends ModalDialog

## Result of one of the last games: own outcome and every player by place.

@export var list: VBoxContainer
@export var line_scene: PackedScene


func open_game(record: GameRecord) -> void:
	for child in list.get_children():
		list.remove_child(child)
		child.queue_free()
	for player in record.data.get("players", []):
		var line := line_scene.instantiate() as ListLine
		list.add_child(line)
		var who := "Вы" if bool(player.get("me", false)) else str(player.get("name", "?"))
		line.setup("%d. %s" % [int(player.get("place", 0)), who], _note(player, str(record.data.get("mode", ""))))
		if bool(player.get("me", false)):
			line.caption_label.theme_type_variation = &"NoirValue"
	open_dialog(record.title(), "%s\n%s" % [record.outcome(), GameRecord.when_text(int(record.data.get("started", 0)))])


func _note(player: Dictionary, mode: String) -> String:
	if bool(player.get("forfeit", false)):
		return "сдача" if mode == "series" else "ушёл"
	var minus := int(player.get("minus", -1))
	return "−%d" % minus if minus > 0 else ("0" if minus == 0 else "")
