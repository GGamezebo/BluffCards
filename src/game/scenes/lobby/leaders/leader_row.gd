class_name LeaderRow
extends PanelContainer

## One place of a leaderboard: rank, face, name, score. The player's highlighted row is the inherited
## scene `leader_row_me.tscn`.

@export var rank_label: Label
@export var portrait: Portrait
@export var name_label: Label
@export var score_label: Label
@export var icon: TextureRect


func setup(row: Dictionary, style: LeaderboardStyle) -> void:
	var mine := bool(row.get("me", false))
	rank_label.text = str(int(row.get("rank", 0)))
	portrait.portrait_id = int(row.get("avatar", 0))
	name_label.text = "Вы" if mine else str(row.get("name", "?"))
	score_label.text = style.score_text(int(row.get("score", 0)))
	icon.visible = style.board == "streak"
	icon.texture = style.icon
	icon.self_modulate = style.icon_tint_mine if mine else style.icon_tint
