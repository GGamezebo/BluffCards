class_name ThrowLook
extends Resource

## One throw at an opponent (tomato, rose…): its picture in flight and what it leaves on the target.
## The impact is data: an optional stamp over the portrait plus bits flying out of it, so a new
## throw is a new `.tres` in `throws/` and one entry in `ReactionSet.throw_looks`.

enum Category { NEGATIVE, POSITIVE }

@export var category: Category = Category.NEGATIVE
## Keep the same object visible after landing.
@export var gift: bool = false
## Picture in flight and on the reactions chip.
@export var icon: Texture2D
## Name for the chip's tooltip («Помидор»).
@export var title: String = ""
## Whole turns during the flight.
@export var spin_turns: float = 1.0
## Size in flight: share of the common `throw_px`.
@export_range(0.5, 2.5) var flight_scale: float = 1.0
## Mark left on the target (splat, lipstick); empty = none.
@export var stamp: Texture2D
## Stamp size: share of the target's smaller side.
@export_range(0.2, 2.0) var stamp_scale: float = 0.9
## Bits flying out of the hit (drops, shell, petals, hearts); empty = none.
@export var particle: Texture2D
## One whole piece that jumps off the hit (the cherry of a cake); empty = none.
@export var topping: Texture2D
## Its size: share of the target's smaller side.
@export_range(0.05, 1.0) var topping_scale: float = 0.3
## Tint of the bits (white art).
@export var particle_tint: Color = Color.WHITE
@export_range(0, 16) var particle_count: int = 6
## How far the bits fly out, px.
@export var particle_spread: float = 70.0
## Pull on the bits, px/s²: positive falls, negative floats up (hearts).
@export var particle_gravity: float = 600.0
