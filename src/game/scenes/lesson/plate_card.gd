class_name PlateCard
extends Control

## One card in the picture of a comic plate: an open face, or a closed card with its claimed rank.
## Both are drawn in the scene; the closed one keeps its table size there and is only scaled.

@export var face: CardFace
@export var back: CardBack


## `{"card": id}` = face up, `{"claim": rank}` = closed.
func setup(card: Dictionary) -> void:
	face.visible = card.has("card")
	back.visible = not face.visible
	if face.visible:
		face.card = int(card["card"])
	else:
		back.setup(0, false, false, int(card.get("claim", -1)))
