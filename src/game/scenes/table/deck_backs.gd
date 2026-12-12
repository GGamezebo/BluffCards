class_name DeckBacks
extends Resource

## Card backs of the noir club decks (assets/art/noir/backs, prep_card_backs.py): the green «Классика»,
## the black leather, art deco and casino. The table deals with one of them, picked at random when it opens.

@export var backs: Array[Texture2D] = []


func pick() -> Texture2D:
	return backs.pick_random() if not backs.is_empty() else null
