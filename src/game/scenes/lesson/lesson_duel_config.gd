class_name LessonDuelConfig
extends Resource

## Numbers of the first mission's duel with Masha (`LessonDuel`, `MashaBot`).

@export_group("Deal")
## Ranks of the small deck, four cards each (9 = «В» … 12 = «Т»).
@export var ranks: Array[int] = [9, 10, 11, 12]
## Cards in a full hand, as in the real game. Some must stay in the deck, or everybody knows everything.
@export var hand_size: int = 7
@export_group("Masha")
## Base wish to say «Не верю».
@export_range(0.0, 1.0) var suspicion: float = 0.4
## Added when her own cards prove that a card of the packet is false.
@export_range(0.0, 1.0) var sure_lie_bonus: float = 0.5
## Added for every card of the packet after the first one.
@export_range(0.0, 0.5) var packet_doubt: float = 0.05
## Taken off for every card of the pile: a big one is scary to take.
@export_range(0.0, 0.1) var pile_fear: float = 0.01
## Chance to slip a false card into an honest packet.
@export_range(0.0, 1.0) var padding: float = 0.5
## Chance to open a round with a rank she does not play at all.
@export_range(0.0, 1.0) var pure_bluff: float = 0.6
## She lays at most this many cards at once: a gentle rival for the first game, it is the big packets
## that empty a hand.
@export var most_cards: int = 2
