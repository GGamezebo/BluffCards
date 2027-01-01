class_name ResultWide
extends MarginContainer

## The result on a PC screen: at the left the player's big portrait before the night city, their card and the
## buttons, at the right the table of places with «Момент партии». It only holds places: the blocks themselves are
## the phone's own, `result.gd` moves them here in a wide window and back in a narrow one.

@export_group("Nodes")
@export var hero_slot: Container
@export var dock_slot: Container
@export var title_slot: Container
## Headers, places and the moment; scrolls only when opened rows need more than the screen.
@export var table_slot: Container
@export var scroll: ScrollContainer
@export var busts: Array[ClubBust]
@export_group("Feel")
## Height of a row of 4 players; 6 rows keep the height of the phone.
@export var roomy_row: float = 120.0
@export var dense_row: float = 96.0
## Width of the packet's fan in the moment.
@export var fan_width: float = 400.0
## Who left early stands in the shade.
@export var left_shade: Color = Color(0.5, 0.5, 0.5, 1.0)


## `people` = [{avatar, left}]: the player, or those who have won together (the first three).
func show_people(people: Array) -> void:
	for i in busts.size():
		var bust := busts[i]
		bust.visible = i < people.size()
		if bust.visible:
			bust.portrait_id = int(people[i]["avatar"])
			bust.modulate = left_shade if people[i]["left"] else Color.WHITE


func row_height(rows: int) -> float:
	return dense_row if rows > 4 else roomy_row
