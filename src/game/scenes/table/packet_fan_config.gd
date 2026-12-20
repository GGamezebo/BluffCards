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
## The rank corner of a card is this tall (card heights, tilt included): on a low board the rows lie
## at least this far apart, so the last card of every row shows its rank whole …
@export_range(0.15, 0.45) var index_band: float = 0.3
## … the arc flattens for it, down to this share of its opening, and no further.
@export_range(0.05, 1.0) var flat_min: float = 0.3

@export_group("Rank corner")
## When even the flattest arc leaves less than `index_band` between rows, the rank of a claim card
## (the top label only) is raised to the card's top and shrunk until its glyph fits under the rows in
## front. The glyph spans this far down from the top of a card (card heights) …
@export_range(0.1, 0.4) var index_glyph: float = 0.26
## … and from this far to this far across it (card heights).
@export var index_left: float = 0.017
@export var index_right: float = 0.283
## It never shrinks below this share of its size …
@export_range(0.2, 1.0) var index_min: float = 0.4
## … keeps this much (card heights) clear of the row in front …
@export_range(0.0, 0.05) var index_gap: float = 0.01
## … and the cover is looked for in steps of this many card heights, at this many points across it.
@export_range(0.001, 0.02) var index_probe: float = 0.004
@export_range(2, 9) var index_samples: int = 5
