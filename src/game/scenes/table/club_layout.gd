class_name ClubLayout
extends Resource

## Phone layout of the club room tables (4 and 6 players) in portrait: every place and size as on the
## mocks `concept/style-studies/noir-club/minimal-table-4p.webp` (640 × 1280) and
## `minimal-table-6p.png` (same arc, scaled to 640 wide). Numbers are mock px; on screen they are
## × (main column width / `width`), counted from the top of the safe frame, so the seats, the rail
## and the claim fan stand where the mock has them; the hand frame is as tall as the mock's. The deck
## is smaller than the mock's and lies in its own room at the left, a fixed distance above the hand
## frame (its top = `hand_top`); the claim fan stands right of it. The bottom bar keeps the table's own
## look. Extra height beyond the padding goes to the board.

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
## Box of the claim fan (its middle card stands this tall at most): right of the deck's room.
@export var fan_box: Rect2 = Rect2(157.0, 482.0, 432.0, 210.0)
@export var fan_card_height: float = 186.0
## Room kept free at each side of the widest packet (39 cards): it never reaches the deck.
@export var fan_side_room: float = 82.0
## Box of the opening rank picker (three rows of 5 · 5 · 3), clear of the deck; it moves with the fan.
@export var picker_box: Rect2 = Rect2(170.0, 469.0, 438.0, 300.0)
## Hand frame on the mock, top and bottom: its height is the hand's; the deck stands this far
## above the real one.
@export var hand_top: float = 845.0
@export var hand_bottom: float = 1097.0
## Share of the extra board height (real hand top below the mock's) the fan moves down too: 0 keeps
## it under the rail, 1 keeps it on the deck.
@export_range(0.0, 1.0) var fan_follow: float = 0.5
## Deck: centre of its bottom edge and the height of its top card. It stands still in every state.
@export var deck_bottom: Vector2 = Vector2(66.0, 757.0)
@export var deck_card_height: float = 110.0
## Deck card height the count tokens (deck, pile) are sized for: a smaller deck keeps them as big.
@export var count_card_height: float = 150.0


func seat_margin(three: bool) -> float:
	return margin_3 if three else margin_5


func seat_gap(three: bool) -> float:
	return gap_3 if three else gap_5


func seat_widths(three: bool) -> PackedFloat32Array:
	return widths_3 if three else widths_5


func seat_drops(three: bool) -> PackedFloat32Array:
	return drops_3 if three else drops_5


func seat_top(three: bool) -> float:
	return top_3 if three else top_5


func seat_height(three: bool) -> float:
	return height_3 if three else height_5
