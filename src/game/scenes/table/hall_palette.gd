class_name HallPalette
extends Resource

## Colours of the paid tournaments' halls in ascending fee order (100, 500, 2500, 10000, 50000).
## `ClubRoom` dresses itself again on `changed`.

## Light of the hall: multiplies the cloth with its lights. 2500 is amber brown, not red: a red cloth hides the red
## penalty light.
@export var cloths: Array[Color] = []
## The air behind the players: the hall's own hue, darker and calmer than its cloth. Not a share of the cloth's tint:
## a little red over the teal gives only grey.
@export var airs: Array[Color] = []
