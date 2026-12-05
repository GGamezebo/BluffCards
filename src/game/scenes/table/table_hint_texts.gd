class_name TableHintTexts
extends Resource

## First-time hints of the table: hint id → text. Placeholders: {name} — the player whose packet
## is on the table, {claim} — the claim in plural («короли»). Edit the wording in the `.tres`.

## Off: the table shows no first-time hints at all (instructions and buttons still explain the turn).
@export var enabled: bool = true
@export var texts: Dictionary = {}


func text(id: String, values: Dictionary = {}) -> String:
	return str(texts.get(id, "")).format(values)
