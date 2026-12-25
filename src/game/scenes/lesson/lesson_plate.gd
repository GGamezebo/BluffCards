class_name LessonPlate
extends Resource

## What one comic plate of the lesson says and shows (`ComicPlate`).

@export var title: String = ""
@export_multiline var text: String = ""
## Main answer of the player; a tap anywhere does the same while it is the only one.
@export var action: String = "Дальше"
## The other answers under the main one ("" = none).
@export var second_action: String = ""
@export var third_action: String = ""
## Above 0 the plate has no buttons and goes by itself after this long (or at a tap).
@export var hold_sec: float = 0.0
@export_group("Picture")
@export var art: Texture2D
## Part of `art` in the panel, in texture pixels; its shape should be close to the panel's (640 × 450).
@export var art_region: Rect2 = Rect2(600, 0, 1060, 746)
## The picture looks the other way.
@export var mirrored: bool = false
## Where the balloon's tail stands along its top edge.
@export_range(0.0, 1.0) var tail_x: float = 0.5
@export_group("Extras")
## Shout in the star at the panel's corner («−1»), "" = no star.
@export var burst: String = ""
