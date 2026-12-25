class_name LessonPlate
extends Resource

## What one comic plate of the lesson says and shows (`ComicPlate`).

@export var title: String = ""
@export_multiline var text: String = ""
## Main button; a tap anywhere does the same while there is no second one.
@export var action: String = "Дальше"
## The other way out under the main button ("" = none).
@export var second_action: String = ""
@export_group("Picture")
@export var art: Texture2D
## Part of `art` in the panel, in texture pixels; its shape should be close to the panel's (640 × 450).
@export var art_region: Rect2 = Rect2(600, 0, 1060, 746)
## The picture looks the other way.
@export var mirrored: bool = false
## Where the balloon's tail stands along its top edge.
@export_range(0.0, 1.0) var tail_x: float = 0.5
@export_group("Extras")
## Shout in the star at the panel's corner («20 %»), "" = no star.
@export var burst: String = ""
## A row of open cards over the text (up to five), empty = none.
@export var cards: Array[int] = []
## The card of the row that stands out, -1 = none.
@export var star_card: int = -1
