class_name ClubLayout
extends Resource

## Phone layout of the club room tables (4 and 6 players) in portrait: every place and size as on the
## mocks `concept/style-studies/noir-club/minimal-table-4p.webp` (640 × 1280) and
## `minimal-table-6p.png` (same arc, scaled to 640 wide). Numbers are mock px; on screen they are
## × (main column width / `width`), counted from the top of the safe frame, so the seats, the rail
## and the claim fan stand where the mock has them; the hand frame is as tall as the mock's. The claim
## fan, the rank picker and the opened card stand in the middle of the column; the deck, smaller than
## the mock's, lies at the left edge of the table, partly beyond it, between the rail and the hand. The
## bottom bar keeps the table's own look. Extra height beyond the padding goes to the board.

## Width of the mock: the main column on screen.
@export var width: float = 640.0
## Height of the safe frame on the mock (top bar to bottom bar): a shorter frame shrinks the whole
## layout to fit, a taller one keeps the mock's scale.
@export var fit_height: float = 1207.0
## Height of the mock's bottom bar: a taller bar of the table takes its excess from that empty room.
@export var bar_height: float = 84.0
## Extra padding inside the safe frame, in mock pixels.
@export var max_padding: float = 56.0
@export_range(0.0, 1.0) var pad_top_share: float = 0.25
## Top of the safe frame on the mock (the canvas keeps this much above the top bar).
@export var frame_top: float = 7.0

@export_group("Seats of 3")
## Gap of the outer seats from the mock edges and between seats.
@export var margin_3: float = 45.0
@export var gap_3: float = 16.0
## Seat widths left to right: the middle one is a little wider.
@export var widths_3: PackedFloat32Array = PackedFloat32Array([170.0, 178.0, 170.0])
## How much lower each seat stands than the middle one: they follow the rail down to the sides.
@export var drops_3: PackedFloat32Array = PackedFloat32Array([14.0, 0.0, 14.0])
## Top of the middle arch and the seat height (arch top to plate bottom).
@export var top_3: float = 152.0
@export var height_3: float = 243.0

@export_group("Seats of 4")
## Four opponents: only in a tournament's final watched by a player who did not reach it.
@export var margin_4: float = 24.0
@export var gap_4: float = 8.0
@export var widths_4: PackedFloat32Array = PackedFloat32Array([142.0, 142.0, 142.0, 142.0])
@export var drops_4: PackedFloat32Array = PackedFloat32Array([24.0, 0.0, 0.0, 24.0])
@export var top_4: float = 158.0
@export var height_4: float = 234.0

@export_group("Seats of 5")
@export var margin_5: float = 17.0
@export var gap_5: float = 4.0
@export var widths_5: PackedFloat32Array = PackedFloat32Array([118.0, 118.0, 118.0, 118.0, 118.0])
@export var drops_5: PackedFloat32Array = PackedFloat32Array([30.0, 12.0, 0.0, 12.0, 30.0])
@export var top_5: float = 169.0
@export var height_5: float = 224.0

@export_group("Rail")
## Top edge of the rail in the middle; the arc itself (depth, power, thickness) is `ClubRoom`'s.
@export var rail_top: float = 418.0

@export_group("Board")
## Box of the claim fan (its middle card stands this tall at most), centred on the column.
@export var fan_box: Rect2 = Rect2(73.0, 482.0, 494.0, 210.0)
@export var fan_card_height: float = 186.0
## Box of the opening rank picker (three rows of 5 · 5 · 3), centred like the fan; it moves with the fan.
@export var picker_box: Rect2 = Rect2(101.0, 469.0, 438.0, 300.0)
## Hand frame on the mock, top and bottom: its height is the hand's; the deck stands this far
## above the real one.
@export var hand_top: float = 845.0
@export var hand_bottom: float = 1097.0
## Share of the extra board height (real hand top below the mock's) the fan moves down too: 0 keeps
## it under the rail, 1 keeps it on the deck.
@export_range(0.0, 1.0) var fan_follow: float = 0.5

@export_group("Deck")
## The deck lies at the left edge of the table (the main column), partly beyond it, as if the cloth
## went on past the screen; it stands still in every state. Height of its top card.
@export var deck_card_height: float = 110.0
## Share of the deck card's width beyond the table's left edge.
@export_range(0.0, 0.6) var deck_hidden: float = 0.33
## Most of it that may go beyond when the widest packet needs the room: the fan comes first.
@export_range(0.0, 0.7) var deck_hidden_max: float = 0.45
## Where the deck with its token lies between the rail's lower edge at the table's left edge (0) and
## the top of the hand frame (1).
@export_range(0.0, 1.0) var deck_between: float = 0.5
## Middle of the deck's count token from the bottom right corner of the deck's bottom card.
@export var deck_count_offset: Vector2 = Vector2(-16.0, -2.0)
## The token keeps at least this far from the table's left edge: it is always seen whole.
@export var deck_count_margin: float = 12.0
## Free space between the deck's visible part (with its token) and the widest packet.
@export var fan_deck_gap: float = 12.0
## The biggest packet the deck makes room for.
@export var fan_most_cards: int = 39
## Deck card height the count tokens (deck, pile) are sized for: a smaller deck keeps them as big.
@export var count_card_height: float = 150.0


## Numbers of a row of 3, 4 or 5 opponents.
func seat_margin(places: int) -> float:
	return margin_3 if places == 3 else (margin_4 if places == 4 else margin_5)


func seat_gap(places: int) -> float:
	return gap_3 if places == 3 else (gap_4 if places == 4 else gap_5)


func seat_widths(places: int) -> PackedFloat32Array:
	return widths_3 if places == 3 else (widths_4 if places == 4 else widths_5)


func seat_drops(places: int) -> PackedFloat32Array:
	return drops_3 if places == 3 else (drops_4 if places == 4 else drops_5)


func seat_top(places: int) -> float:
	return top_3 if places == 3 else (top_4 if places == 4 else top_5)


func seat_height(places: int) -> float:
	return height_3 if places == 3 else (height_4 if places == 4 else height_5)
