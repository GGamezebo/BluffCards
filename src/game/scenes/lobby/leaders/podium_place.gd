class_name PodiumPlace
extends Control

## One of the first three places on a podium: face and name plate. Positions, frames and the
## place number are set in the podium scene.

@export var portrait: Portrait
@export var name_label: Label
@export var score_label: Label
@export var icon: TextureRect


func setup(row: Dictionary, style: LeaderboardStyle) -> void:
	portrait.portrait_id = int(row.get("avatar", 0))
	name_label.text = "Вы" if bool(row.get("me", false)) else str(row.get("name", "?"))
	score_label.text = style.score_text(int(row.get("score", 0)), true)
	icon.visible = style.board != "mastery"
	icon.texture = style.icon
