class_name TableSfx
extends SfxPlayer

## Sounds of the table. The table's parts only report their moments (`ev_*`); the table leads those
## signals here and this node names the sound (`cues`). Buttons and dialogs are `UiSfx`.

@export var cues: TableSfxCues
## Last second that ticked: every second ticks once.
var _ticked: int = 0


func _ready() -> void:
	super._ready()
	if cues == null:
		cues = TableSfxCues.new()


## `chosen` = cards in the choice after the tap.
func card_flicked(lifted: bool, chosen: int) -> void:
	if lifted:
		play(cues.card_chosen, maxi(0, chosen - 1))
	else:
		play(cues.card_returned, chosen)


func card_left(kind: StringName, index: int, _count: int) -> void:
	play(cues.card_left.get(kind), index)


func card_landed(kind: StringName, index: int, _count: int) -> void:
	play(cues.card_landed.get(kind), index)
	if kind == TableMotion.STACK and index == 0:
		play(cues.transfer)


func token_left(kind: StringName) -> void:
	play(cues.token_left.get(kind))


func token_landed(kind: StringName) -> void:
	play(cues.token_landed.get(kind))


func verdict(success: bool) -> void:
	play(cues.bluff if success else cues.truth)


## The local player's time: `seconds` left, shown on the turn plate.
func time_left(seconds: int) -> void:
	if seconds == _ticked:
		return
	_ticked = seconds
	if seconds > 0 and seconds <= cues.countdown_from:
		play(cues.countdown, cues.countdown_from - seconds)
