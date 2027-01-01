@tool
class_name DevSwatch
extends Button

## A colour of `DevHalls`: a hall in its present colour or a ready red to try on it.

## A ready red: the same units as the sliders (degrees, per cent, per cent).
@export var hue: float = 0.0
@export var saturation: float = 100.0
@export var brightness: float = 100.0
## Drawn white, tinted with the colour it stands for.
@export var paint: CanvasItem
