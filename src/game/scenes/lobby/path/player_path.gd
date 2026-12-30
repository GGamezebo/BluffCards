class_name PlayerPath
extends RefCounted

## The way from level 1 to 100 as plain data for «Путь игрока»: which prizes stand at which level, what the player may
## do with each, which empty levels fold into ranges. The server says everything: `level_rewards` is the catalogue,
## `level_items` and `level_grants` are what is owned. Nothing is guessed from the level alone.

## Of a prize for this player: not reached · reached, the server has not given it yet · owned, may be put on · what the
## others see now · owned and works by itself (no slot).
enum State {LOCKED, WAITING, IDLE, WORN, OPEN}

const TOP := 100
## A run of empty levels this long folds into one row.
const FOLD_FROM := 4

var level: int = 1
## Experience left to `level + 1` when that level has a prize and nothing else is asked for; 0 = not told.
var left_xp: int = 0
## Lifetime prestige asked for by the next level and still missing, 0 = nothing.
var prestige_need: int = 0
## Level → its prizes in a steady order: {key, look, id, words, picture, state, level}.
var prizes: Dictionary[int, Array] = {}


static func of(profile: PlayerProfile, looks: RewardSet) -> PlayerPath:
	var path := PlayerPath.new()
	path.level = clampi(profile.level, 1, TOP)
	# What is owned stays at the level it was given at, even if the catalogue has moved or lost it.
	var known: Dictionary[String, bool] = {}
	for item in profile.level_items + profile.level_grants:
		path._add(item, true, known, profile, looks)
	for item in profile.level_rewards:
		path._add(item, false, known, profile, looks)
	if path.level < TOP and profile.level_prestige_need > profile.prestige:
		path.prestige_need = profile.level_prestige_need
	if path.level < TOP and path.prestige_need == 0 and profile.level_xp_need > 0 and path.prizes.has(path.level + 1):
		path.left_xp = maxi(0, profile.level_xp_need - profile.level_xp)
	return path


## A level is reached but the server has not given its prize: the profile is worth asking again.
func waits() -> bool:
	return prizes.values().any(func(row: Array) -> bool: return row.any(func(prize: Dictionary) -> bool: return prize["state"] == State.WAITING))


## Rows from the first level to the last: {level} or a folded range {from, to, open}. `unfolded` = levels whose range
## the player has opened: its row stays as the lid and the levels follow it.
func rows(unfolded: Dictionary[int, bool] = {}) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var at := 1
	while at <= TOP:
		var to := at
		while to <= TOP and _is_far_and_empty(to):
			to += 1
		if to - at >= FOLD_FROM:
			var open := unfolded.has(at) or unfolded.has(to - 1)
			out.append({"from": at, "to": to - 1, "open": open})
			if open:
				for step in range(at, to):
					out.append({"level": step})
			at = to
		else:
			for step in range(at, maxi(to, at + 1)):
				out.append({"level": step})
			at = maxi(to, at + 1)
	return out


## The current level and its two neighbours are always rows of their own.
func _is_far_and_empty(step: int) -> bool:
	return not prizes.has(step) and absi(step - level) > 1


func _add(item: Dictionary, owned: bool, known: Dictionary[String, bool], profile: PlayerProfile, looks: RewardSet) -> void:
	var key := RewardSet.key_of(item)
	if known.has(key):
		return
	known[key] = true
	var words := looks.words_of(item)
	if words.is_empty():
		return # Of a later version: still owned, only not shown.
	var id := str(item.get("id", ""))
	var look := looks.look_of(str(item["kind"]))
	var at := clampi(int(item.get("level", 1)), 1, TOP)
	var state := State.LOCKED if at > level else State.WAITING
	if owned:
		state = State.OPEN if not look.has_slot() else State.WORN if look.is_worn(profile, id) else State.IDLE
	if not prizes.has(at):
		prizes[at] = []
	prizes[at].append({"key": key, "look": look, "id": id, "words": words, "picture": look.picture(id), "state": state, "level": at})
