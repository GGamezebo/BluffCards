class_name MashaBot
extends RefCounted

## Masha's moves in the first mission. She knows only what a person in her seat would
## (`LessonDuel.seat_view`), like the bots of the server (server/ts/src/bot.ts); her temper is in
## `LessonDuelConfig`.

const LEAST_CHANCE := 0.05
const MOST_CHANCE := 0.95


## {"pick"} = opens that card of the packet, {"cards", "rank"} = lays cards.
static func decide(seen: Dictionary, cfg: LessonDuelConfig, rng: RandomNumberGenerator) -> Dictionary:
	var move := _reply(seen, cfg, rng) if seen["phase"] == "reply" else _open(seen, cfg, rng)
	if move.has("cards"):
		# From the end, so that a slipped card stays in.
		move["cards"] = (move["cards"] as Array).slice(-cfg.most_cards)
	return move


static func _reply(seen: Dictionary, cfg: LessonDuelConfig, rng: RandomNumberGenerator) -> Dictionary:
	var hand: Array = seen["hand"]
	var claim: int = seen["claim"]
	var size: int = seen["packet"]
	var honest := _of_rank(hand, claim)
	var chance := cfg.suspicion + cfg.packet_doubt * (size - 1) - cfg.pile_fear * int(seen["pile"])
	if size > LessonDuel.FOUR - honest.size():
		chance += cfg.sure_lie_bonus
	if seen["mandatory"] or rng.randf() < clampf(chance, LEAST_CHANCE, MOST_CHANCE):
		return {"pick": rng.randi_range(0, size - 1)}
	var cards := honest
	if cards.is_empty() or rng.randf() < cfg.padding:
		cards = cards + _junk(hand, claim, 1, rng)
	return {"cards": cards, "rank": claim}


static func _open(seen: Dictionary, cfg: LessonDuelConfig, rng: RandomNumberGenerator) -> Dictionary:
	var hand: Array = seen["hand"]
	var live: Array = (seen["ranks"] as Array).filter(func(rank: int) -> bool: return not (seen["dead"] as Array).has(rank))
	var best: int = live[0]
	for rank: int in live:
		if _of_rank(hand, rank).size() > _of_rank(hand, best).size():
			best = rank
	if rng.randf() < cfg.pure_bluff:
		var named: Array = live.filter(func(rank: int) -> bool: return rank != best)
		if not named.is_empty():
			var rank: int = named[rng.randi_range(0, named.size() - 1)]
			var lie := _junk(hand, rank, rng.randi_range(1, 2), rng)
			if not lie.is_empty():
				return {"cards": lie, "rank": rank}
	var cards := _of_rank(hand, best)
	if rng.randf() < cfg.padding:
		cards = cards + _junk(hand, best, 1, rng)
	return {"cards": cards, "rank": best}


static func _of_rank(hand: Array, rank: int) -> Array:
	return hand.filter(func(card: int) -> bool: return Cards.rank_of(card) == rank)


## Up to `count` cards of other ranks, first of those closest to a four.
static func _junk(hand: Array, but: int, count: int, rng: RandomNumberGenerator) -> Array:
	var pool: Array = []
	for card: int in hand:
		if Cards.rank_of(card) != but:
			pool.append([_of_rank(hand, Cards.rank_of(card)).size() + rng.randf(), card])
	pool.sort_custom(func(a: Array, b: Array) -> bool: return a[0] > b[0])
	return pool.slice(0, count).map(func(entry: Array) -> int: return entry[1])
