class_name TableSfxCues
extends Resource

## Which sound every moment of the table plays (`TableSfx`). A new kind of flight = one entry in
## `card_left` / `card_landed`, no code; an empty cue is silence.

@export_group("Hand")
## A hand card joins the choice; the series climbs with the number of chosen cards.
@export var card_chosen: SfxCue
## A chosen card goes back.
@export var card_returned: SfxCue
## The hand closes the gaps after cards left it.
@export var hand_closed: SfxCue
## The pointer runs over a claim card that can be opened.
@export var card_hovered: SfxCue
## A claim card is picked for the check.
@export var card_picked: SfxCue

@export_group("Flights")
## Kind of flight (`TableMotion`) → a card lifts off. The step is the card's place in its batch.
@export var card_left: Dictionary[StringName, SfxCue] = {}
## Kind of flight → a card touches down.
@export var card_landed: Dictionary[StringName, SfxCue] = {}
## Kind of token («reveal», «turn») → it lifts off.
@export var token_left: Dictionary[StringName, SfxCue] = {}
## Kind of token → it lands.
@export var token_landed: Dictionary[StringName, SfxCue] = {}
## The deck is shuffled before a deal.
@export var shuffle: SfxCue
## A big pile starts to move (from the table's `big_pile` cards on).
@export var avalanche: SfxCue
## …and falls on its new owner.
@export var avalanche_landed: SfxCue

@export_group("Check")
## The opened card turns over.
@export var card_flipped: SfxCue
## First contact of a transferred packet with the pile.
@export var transfer: SfxCue
## Checker's miss and catch sounds, also used for our own loss and success as claimant.
@export var truth: SfxCue
@export var bluff: SfxCue

@export_group("News")
## A hand empties into the packet: the next move can only be a check.
@export var last_cards: SfxCue
## A player without cards leaves the deal.
@export var player_out: SfxCue
## First place confirmed while the table is still playing.
@export var win: SfxCue
## Masha's comic plate slams in (the first real game).
@export var plate_shown: SfxCue

@export_group("Bonus")
## The own bonus for a good move flashes up.
@export var award: SfxCue
## Its chips land on the own plate (step = chip).
@export var award_landed: SfxCue

@export_group("Four")
## The four cards arrive one after another (step = card).
@export var four_gathered: SfxCue
## The fan of four stands open.
@export var four_news: SfxCue
## The fan folds into a stack.
@export var four_folded: SfxCue
## The stack flies off towards its rank.
@export var four_left: SfxCue
## The slot of the rank takes the four.
@export var four_stored: SfxCue
## The four's «−1» lands on its player's minus badge: a clay chip laid low.
@export var four_penalty: SfxCue

@export_group("Turn")
## The move comes to the local player.
@export var my_turn: SfxCue
## Each of the last `countdown_from` seconds of the local player's move.
@export var countdown: SfxCue
## Last seconds that tick; 0 = silence.
@export_range(0, 30) var countdown_from: int = 5

@export_group("Talk")
## A player's emotion or phrase shows over a portrait or the own plate.
@export var reaction: SfxCue
## A thrown thing leaves its player.
@export var throw_launch: SfxCue
## A thrown thing lands, by throw id (tomato, rose, egg, beer, kiss, cake); a missing id plays `reaction`.
@export var throw_hits: Array[SfxCue] = []
