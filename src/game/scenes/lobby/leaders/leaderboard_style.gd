class_name LeaderboardStyle
extends Resource

## Look and wording of one leaderboard tab (season, streak, mastery, hall, rich). A new board = a new `.tres`
## and a podium in `leaders_window.tscn`; the server knows it by `board`.

## Board id of RPC bc_leaders.
@export var board: String = "season"
## Always visible under the category name.
@export var description: String
@export_multiline var explanation: String
@export var light: Color
@export_range(0.0, 1.0) var monochrome: float = 0.0
@export var heading: String = "СЕЗОН %d"
## Shows the time left in the season next to the heading.
@export var seasonal: bool = true
## What the score counts, for the goal line: 1 …, 2 …, 5 ….
@export var unit_forms: PackedStringArray = ["престижа", "престижа", "престижа"]
@export var icon: Texture2D
@export var icon_tint: Color = Color(0.851, 0.702, 0.4, 1)
## On the player's highlighted row.
@export var icon_tint_mine: Color = Color(0.973, 0.91, 0.69, 1)
## Shown while nobody is in the table.
@export_multiline var empty_text: String = "Таблица пока пуста."
## How to get into the table, for a player who is not there.
@export_multiline var join_text: String = "Займите призовое место в платном турнире, чтобы попасть в таблицу"


func score_text(score: int, compact: bool = false) -> String:
	if board == "mastery":
		return ("%0.2f" % (score / 100.0)).trim_suffix("0").trim_suffix("0").trim_suffix(".").replace(".", Cards.decimal_mark()) + "%"
	return Cards.chips_short(score) if compact else Cards.chips(score)
