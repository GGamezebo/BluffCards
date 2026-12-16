class_name HandFanConfig
extends Resource

## Feel of the hand's fan (`HandFan`): how far it opens, how it straightens as the hand grows, how
## big its cards are. The card size answers to the screen only, so every hand has the same cards.
## `hand_fan.tres` = the framed hand, `hand_fan_open.tres` = the open hand of the club room.
## Sizes are scene units unless they say «share».

@export_group("Card")
## Width of a card as a share of its height (the cards on the cloth are 5:7).
@export_range(0.5, 1.0) var aspect: float = 0.714
## Cards are this tall when the hand's area has room for it (the club room sets the cloth's card).
@export var max_height: float = 226.0
## Widest gap between neighbouring columns, as a share of a card's width (below 1 they overlap).
@export_range(0.3, 1.0) var max_pitch: float = 0.74

@export_group("Index")
## Widest strip for the rank and the small suit, as a share of a card's width (a tight fan narrows it).
@export_range(0.2, 0.6) var index_width: float = 0.4
## Rank font as a share of the open part of a card: the whole card, or the row step inside a stack.
@export_range(0.1, 0.5) var rank_share: float = 0.21
@export_range(0.3, 0.8) var rank_share_row: float = 0.5
## Small suit as a multiple of the rank font.
@export_range(0.3, 1.2) var suit_share: float = 0.68
## Top of the small suit below the card's top, as a multiple of the rank font.
@export_range(1.0, 1.5) var suit_drop: float = 1.26
## Big pip as a share of a card's width, and its centre as a share of the card.
@export_range(0.1, 0.8) var pip_share: float = 0.4
@export var pip_at := Vector2(0.5, 0.62)

@export_group("Arc")
## Tilt between neighbouring cards of a short hand, degrees.
@export var tilt_step_deg: float = 4.4
## The whole fan never opens wider than this, degrees.
@export var tilt_max_deg: float = 27.0
## The fan straightens with the number of ranks side by side: full arc up to `bend_from` columns …
@export var bend_from: int = 7
## … down to `bend_min` of it from this many columns on.
@export var bend_to: int = 13
@export_range(0.0, 1.0) var bend_min: float = 0.5
## Share of the arc left with 1, 2, 3, 4 cards of one rank on top of each other: deep stacks stand
## almost upright.
@export var bend_by_rows: PackedFloat32Array = PackedFloat32Array([1.0, 0.75, 0.42, 0.2])

@export_group("Rows")
## How much of a card its neighbour below in the same rank leaves open, as a share of its height:
## the rank and the suit must stay readable. Rows come closer only when the area is too low for it.
@export_range(0.2, 0.6) var row_step: float = 0.42
## Least share of the front card inside the area with 1, 2, 3, 4 rows; the rest may be cropped by the
## hand's frame or covered by the bottom bar, so the upper rows stay readable.
@export var front_visible: PackedFloat32Array = PackedFloat32Array([1.0, 0.62, 0.5, 0.4])

@export_group("Place")
## On: the outer cards of the arc stay inside the area too (a framed hand, centred in its frame).
## Off: only the middle card is measured, the outer ones may sink under the bottom bar.
@export var edges_inside: bool = true
## Open hand: it rests this share of a card lower, closer to the player, while its front row stays
## in sight.
@export_range(0.0, 0.5) var rest_drop: float = 0.0

@export_group("Choice")
## A chosen card rises along its own tilt by this share of its height …
@export_range(0.0, 0.3) var lift: float = 0.1
## … but inside a stack by no more than this share of the row step: the index above must stay readable.
@export_range(0.0, 1.0) var lift_row_max: float = 0.16
