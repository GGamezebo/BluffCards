class_name ReactionSet
extends Resource

## Every reaction this version can show (concept/reactions.md): the free ones first (8 phrases, 8 emotions, 5 throws),
## then those that are rewards of levels. An id = the number of the protocol: it never moves, a new one goes to the
## end, also on the server (`REWARD_REACTIONS`). Anybody's reaction is drawn; sending asks `is_open`.

@export var phrases: PackedStringArray = []
@export var emoji: Array[Texture2D] = []
## Throws in id order: picture, flight and impact of each.
@export var throw_looks: Array[ThrowLook] = []
## Reactions that must be earned: `kind:number` → key of the reward (`RewardSet.key_of`). The others are free.
@export var rewards: Dictionary[String, String] = {}
## Emotions with an animation of their own: id → scene with `play()`.
@export var medals: Dictionary[int, PackedScene] = {}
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


## The player may send it: free, or its reward is owned (`owns`: key of a reward → bool).
func is_open(key: String, owns: Callable) -> bool:
	return has_key(key) and (not rewards.has(key) or (owns.is_valid() and owns.call(rewards[key])))


## Numbers of the reactions of `kind` the player may send, in order.
func open_ids(kind: String, owns: Callable) -> Array[int]:
	var out: Array[int] = []
	for id in count(kind):
		if is_open(ReactionUsage.key(kind, id), owns):
			out.append(id)
	return out


## The number of the reaction a reward opens, -1 = none in this version.
func id_of_reward(reward: String) -> int:
	var key: Variant = rewards.find_key(reward)
	return ReactionUsage.id_of(key) if key != null else -1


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
