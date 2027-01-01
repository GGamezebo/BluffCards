extends "res://src/game/scenes/lobby/leaders/season_dialog.gd"

## The season envelope of the dev tools. Shown to nobody in particular: no season is ever marked as seen.

const TOPS: Array[int] = [1, 5, 10, 20, 35, 50]
const CHIPS_OF: Array[int] = [5000, 2500, 1500, 800, 400, 200]

var _note := ""


## A picture only, nothing is paid. `index` = the prize tier, the best first.
func preview(index: int) -> void:
	_tell({"season": 2, "rank": TOPS[index], "top": TOPS[index], "chips": CHIPS_OF[index], "king": index == 0}, "Предпросмотр Dev")


## The server has just paid its test prize.
func paid() -> void:
	_tell({"season": 0, "rank": 50, "top": 50, "chips": 200, "king": false}, "Тестовая выплата")


func _tell(data: Dictionary, note: String) -> void:
	_note = note
	present(data, "")
	title_label.text = "Dev · Конверт сезона"
	hint.text = note


func _act() -> void:
	super()
	if visible:
		hint.text = _note
