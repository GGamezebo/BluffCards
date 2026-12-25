class_name CupLook
extends Resource

## Look of one paid trophy row: its short name, the metal of the cup and the colours of the card.

## Short name of the tier, written in the accent colour.
@export var title: String = "Золото"
## Name, thin edging and glow colour of the row.
@export var accent: Color = Color(0.93, 0.76, 0.38)
## Card background at the top, graded down to `bg_bottom`.
@export var bg_top: Color = Color(0.1, 0.26, 0.27)
## Card background at the bottom.
@export var bg_bottom: Color = Color(0.03, 0.09, 0.1)
## Painted award: a region of the atlas `club_awards.webp` (empty = the row's default picture).
@export var texture: Texture2D
## How far the painted cup is pulled to `metal_dark` / `metal_light` (`cup_metal.gdshader`); 0 = as
## painted, the two colours are not used. Raised for silver and platinum: their warm reflections
## read as bronze on the teal card.
@export_range(0.0, 1.0) var metal_mix: float = 0.0
## Shadows of the metal; keep it near black, or the black pedestal turns grey.
@export var metal_dark: Color = Color(0.5, 0.33, 0.06)
## Highlights of the metal.
@export var metal_light: Color = Color(1.0, 0.86, 0.45)
