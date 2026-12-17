class_name GamePlayerLine
extends PanelContainer

## One player in the result of a finished game («Игры»): place (a crown for the winner), round
## portrait, name (with «ушёл» / «сдался» under it), minuses as the table's red badge, and the chips
## their place brought.

@export_group("Nodes")
@export var place_label: Label
@export var crown: TextureRect
@export var face: Avatar
@export var name_label: Label
@export var note_label: Label
@export var minus_badge: Control
@export var minus_label: Label
@export var coins_box: Control
@export var coins_label: Label


## `player` as GameRecord keeps it (server/ts/src/games.ts); `mode` of that game; `paid` = the table
## pays chips (no coins column at friends' tables).
func setup(player: Dictionary, mode: String, paid: bool) -> void:
	var place := int(player.get("place", 0))
	var me := bool(player.get("me", false))
	place_label.text = str(place) if place > 0 else ""
	place_label.visible = place != 1
	crown.visible = place == 1
	face.avatar_id = int(player.get("avatar", 0))
	face.dimmed = bool(player.get("forfeit", false))
	name_label.text = "Вы" if me else str(player.get("name", "?"))
	note_label.text = note_of(player, mode)
	note_label.visible = not note_label.text.is_empty()
	var minus := int(player.get("minus", 0))
	minus_badge.visible = minus > 0
	minus_label.text = str(minus)
	theme_type_variation = &"NoirRowOn" if me else &"NoirRow"
	coins_box.visible = paid and player.has("coins")
	var coins := int(player.get("coins", 0))
	coins_label.text = "+%s" % Cards.chips(coins) if coins > 0 else "0"


## «сдался», «ушёл, доиграл бот»; empty for who played to the end (minuses are the badge).
static func note_of(player: Dictionary, mode: String) -> String:
	if bool(player.get("forfeit", false)):
		return "сдался" if mode == "series" else "ушёл, доиграл бот"
	return ""
