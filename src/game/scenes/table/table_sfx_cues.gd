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
## The verdict falls on the card: the claim was true / a bluff.
@export var truth: SfxCue
@export var bluff: SfxCue

@export_group("News")
## Any stamp slams onto the felt.
@export var stamp: SfxCue
## «Последние карты!»: a roll up to the stamp.
@export var last_cards: SfxCue
## «Без карт!»: a player leaves the deal.
@export var player_out: SfxCue

@export_group("Four")
## The four cards arrive one after another (step = card).
@export var four_gathered: SfxCue
## «Четвёрка!» pops up.
@export var four_news: SfxCue
## The fan folds into a stack.
@export var four_folded: SfxCue
## The stack flies off towards its rank.
@export var four_left: SfxCue
## The rank takes the four.
@export var four_stored: SfxCue

@export_group("Turn")
## The move comes to the local player.
@export var my_turn: SfxCue
## Each of the last `countdown_from` seconds of the local player's move.
@export var countdown: SfxCue
## Last seconds that tick; 0 = silence.
@export_range(0, 30) var countdown_from: int = 5

@export_group("Talk")
## A player's reaction or throw shows over a portrait.
@export var reaction: SfxCue
## A first-time hint slides in.
@export var hint: SfxCue
