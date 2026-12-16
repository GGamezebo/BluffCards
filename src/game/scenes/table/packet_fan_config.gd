class_name PacketFanConfig
extends Resource

## Feel of the last packet's fan on the cloth (`PacketFan`, packet_fan.tres). Lengths are shares of a
## card's height: a card has one size per screen, the packet only arranges its cards.

@export_group("Card")
## Width of a card as a share of its height.
@export_range(0.5, 1.0) var aspect: float = 0.708

@export_group("Arc")
## Packets of up to this many cards tilt by `short_turn_deg` per card around a close pivot …
@export var short_cards: int = 3
@export var short_turn_deg: float = 13.5
@export var short_reach: float = 3.1
## … longer ones open by `open_deg` + `open_step_deg` per neighbour around a farther one.
@export var open_deg: float = 9.0
@export var open_step_deg: float = 6.3
@export var long_reach: float = 3.2
## A row never opens wider than this, degrees: its outer cards must not hang over the hand.
@export var max_spread_deg: float = 40.0
## The pivot comes no closer to the top of a card than this; a narrower row opens less instead.
@export var reach_min: float = 2.0

@export_group("Rows")
## The fan keeps to its column (the board's middle), at least as wide as this many free cards …
@export var column_cards: int = 3
## … while each card keeps this strip of its rim to tap; then the packet takes one more row …
@export_range(0.05, 0.5) var tap_strip: float = 0.17
## … up to this many, and after that it grows wider than its column.
@export_range(1, 4) var max_rows: int = 3
## A row lies this much lower than the one behind it; closer, down to `row_step_min`, on a low board.
@export_range(0.1, 0.8) var row_step: float = 0.45
@export_range(0.1, 0.8) var row_step_min: float = 0.15
## Height of one row with its hanging outer cards, for choosing how many rows the board can hold.
@export var arc_room: float = 1.26
