class_name PodiumPlace
extends Control

## One ranked portrait with its name and score.

@export var portrait: ClubBust
@export var name_label: Label
@export var score_label: Label


func setup(row: Dictionary, style: LeaderboardStyle) -> void:
	portrait.monochrome = style.monochrome
	portrait.portrait_id = int(row.get("avatar", 0))
	if style.board in ["hall", "mastery"]:
		# Keep the full silhouette. The tall busts need extra room for the shoulders.
		var extended := ClubBust.has_bust(portrait.portrait_id)
		portrait.size = Vector2(114, 162) if extended else Vector2(118, 148)
		portrait.position = Vector2(276.0 - portrait.size.x / 2.0, -6.0 if extended else 0.0)
	name_label.text = "Вы" if bool(row.get("me", false)) else str(row.get("name", "?"))
	score_label.text = style.score_text(int(row.get("score", 0)), true)
	if style.board == "streak" and int(row.get("score", 0)) < 100:
		score_label.text += tr(" подряд")
