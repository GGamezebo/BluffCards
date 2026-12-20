class_name PlayOrder
extends RefCounted

## The order of a played packet. The server keeps the cards as sent (`packet[i] = cards[i]`), a check
## opens `packet[pick]`, so the order the client sends is the order of the slots on the cloth.
## The client shuffles the chosen cards once before sending, so the slot of a card says nothing about
## the order it was picked in or its place in the hand.


## A uniformly shuffled copy (Fisher–Yates; the original order is one of the possible results).
## `rng` makes it repeatable in tests; without it the global generator is used.
static func shuffled(cards: Array, rng: RandomNumberGenerator = null) -> Array[int]:
	var out: Array[int] = []
	for card in cards:
		out.append(int(card))
	for i in range(out.size() - 1, 0, -1):
		var j := rng.randi_range(0, i) if rng != null else randi_range(0, i)
		var kept := out[i]
		out[i] = out[j]
		out[j] = kept
	return out


## Keep one source per confirmed slot, even if the hand hasn't rendered every card yet.
static func align(sources: Array, order: Array, fallback: Rect2) -> Array:
	var by_card := {}
	for source in sources:
		by_card[source["card"]] = source
	var out: Array = []
	for card in order:
		out.append(by_card.get(card, {"card": card, "rect": fallback}))
	return out
