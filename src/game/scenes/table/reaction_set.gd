class_name ReactionSet
extends Resource

## Free reactions of the first release (concept/reactions.md): 8 phrases, 8 emotions, 5 throws.
## Ids match the server ranges (MatchOps).

@export var phrases: PackedStringArray = []
@export var emoji: Array[Texture2D] = []
## Throws in id order: picture, flight and impact of each.
@export var throw_looks: Array[ThrowLook] = []
## Client-side anti-spam mirror of the server rule (the server decides).
@export var gap_sec: float = 3.0
@export var window_sec: float = 10.0
@export var max_in_window: int = 3


func icon(kind: String, id: int) -> Texture2D:
	if kind == "emoji" and id >= 0 and id < emoji.size():
		return emoji[id]
	var look := throw_look(id) if kind == "throw" else null
	return look.icon if look != null else null


func throw_look(id: int) -> ThrowLook:
	return throw_looks[id] if id >= 0 and id < throw_looks.size() else null


## A `kind:id` key (`ReactionUsage`) names a reaction of this set.
func has_key(key: String) -> bool:
	var id := ReactionUsage.id_of(key)
	return id >= 0 and id < count(ReactionUsage.kind_of(key))


## How many reactions of `kind` there are.
func count(kind: String) -> int:
	match kind:
		"phrase":
			return phrases.size()
		"emoji":
			return emoji.size()
		"throw":
			return throw_looks.size()
	return 0


func text(kind: String, id: int) -> String:
	return phrases[id] if kind == "phrase" and id >= 0 and id < phrases.size() else ""
