class_name LessonDuel
extends RefCounted

## One deal of the first mission: the player against Masha by the real rules (concept/rules.md, the
## same as server/ts/src/rules.ts), only with a small deck (`LessonDuelConfig`). Moves return the
## events the server would send, `view()` is the server's view of the player, so the ordinary table
## scene plays it. Cards are 0..51, rank = card / 4. A refused move leaves everything as it was.

const PLAYER := 0
const MASHA := 1
const SEATS := 2
const FOUR := 4
## Moves kept for «История ходов».
const HISTORY_SIZE := 40
const NAMES: Array[String] = ["Вы", "Маша"]
## Portrait ids; Masha looks like the lady of `hero.webp`.
const AVATARS: Array[int] = [0, 52]

var cfg: LessonDuelConfig
var hands: Array[Array] = [[], []]
## Ranks collected as fours, by seat.
var minus: Array[Array] = [[], []]
## Order of leaving with an empty hand and an empty deck, 0 = still playing.
var exits: Array[int] = [0, 0]
## The next card to draw is the last one.
var deck: Array = []
var pile: Array = []
var packet: Array = []
var packets: Array = []
var actor: int = MASHA
var opener: int = MASHA
var last: int = -1
var claim: int = -1
## open | reply | reveal | done
var phase: String = "open"
var reveal: Dictionary = {}
## Masha's own words for her packet ("" = the table shouts the rank).
var said: String = ""
var history: Array = []
var _round: int = 0
var _deal_no: int = 0


func _init(config: LessonDuelConfig) -> void:
	cfg = config
	deck = full_deck()


func full_deck() -> Array:
	var cards: Array = []
	for rank in cfg.ranks:
		for suit in FOUR:
			cards.append(rank * FOUR + suit)
	return cards


## A shuffled deck whose opening hands hold no four. `player_first` = cards the player surely gets.
func shuffled_deck(rng: RandomNumberGenerator, opens: int, player_first: Array = []) -> Array:
	while true:
		var rest := full_deck().filter(func(card: int) -> bool: return not player_first.has(card))
		for i in range(rest.size() - 1, 0, -1):
			var j := rng.randi_range(0, i)
			var card: int = rest[i]
			rest[i] = rest[j]
			rest[j] = card
		var own := player_first.duplicate()
		while own.size() < cfg.hand_size:
			own.append(rest.pop_back())
		var hers: Array = []
		while hers.size() < cfg.hand_size:
			hers.append(rest.pop_back())
		if fours_of(own).is_empty() and fours_of(hers).is_empty():
			# Dealt in turn from the end of the deck: the opener's card lies over the other one's.
			for i in cfg.hand_size:
				rest.append_array([hers[i], own[i]] if opens == PLAYER else [own[i], hers[i]])
			return rest
	return []


## A new deal from `p_deck` (`shuffled_deck`); `opens` draws and moves first.
func start(p_deck: Array, opens: int) -> Array:
	hands = [[], []]
	minus = [[], []]
	exits = [0, 0]
	deck = p_deck.duplicate()
	_deal_no += 1
	_round = 1
	_clear_cloth()
	phase = "open"
	actor = opens
	opener = opens
	history = []
	var events: Array = [{"t": "deal", "seat": -1, "count": _deal_no}]
	history.append(events[0].duplicate())
	_draw(opens, events)
	events.append({"t": "turn", "seat": -1, "to": opens})
	return events


## Why `seat` may not lay these cards ("" = it may), in the server's error codes.
func play_error(seat: int, cards: Array, rank: int) -> String:
	if phase != "open" and phase != "reply":
		return "bad_phase"
	if seat != actor:
		return "not_your_turn"
	if mandatory():
		return "must_check"
	if cards.is_empty():
		return "no_cards"
	for i in cards.size():
		if cards.find(cards[i]) != i or not hands[seat].has(cards[i]):
			return "card_not_in_hand"
	if phase == "open":
		if not cfg.ranks.has(rank):
			return "bad_rank"
		if burned().has(rank):
			return "dead_rank"
	return ""


## Opens a round with `rank` or transfers (`rank` is ignored). [] = refused, see `play_error`.
func play(seat: int, cards: Array, rank: int = -1, line: String = "") -> Array:
	if not play_error(seat, cards, rank).is_empty():
		return []
	var opening := phase == "open"
	if opening:
		claim = rank
		opener = seat
	for card in cards:
		hands[seat].erase(card)
	packet = cards.duplicate()
	packets.append(cards.size())
	pile.append_array(cards)
	last = seat
	actor = other(seat)
	phase = "reply"
	said = line
	var move := {"t": "play", "seat": seat, "count": cards.size(), "rank": claim, "open": opening}
	history.append(move.duplicate())
	return [_private(move, cards), {"t": "turn", "seat": seat, "to": actor}]


func check_error(seat: int, pick: int) -> String:
	if phase != "reply":
		return "bad_phase"
	if seat != actor:
		return "not_your_turn"
	return "" if pick >= 0 and pick < packet.size() else "bad_pick"


## Opens one card of the last packet. `doubt` = the checker's words before it, `says` = the words of
## the one who takes the pile. [] = refused, see `check_error`.
func check(seat: int, pick: int, doubt: String = "", says: String = "") -> Array:
	if not check_error(seat, pick).is_empty():
		return []
	var card: int = packet[pick]
	var truth := Cards.rank_of(card) == claim
	reveal = {"pick": pick, "card": card, "truth": truth, "loser": seat if truth else last, "checker": seat, "rank": claim, "count": pile.size()}
	phase = "reveal"
	history.append({"t": "reveal", "seat": seat, "card": card, "truth": truth, "loser": reveal["loser"]})
	var event := reveal.duplicate()
	event.merge({"t": "reveal", "seat": seat, "doubt": doubt, "says": says})
	return [event]


## The pile goes to the loser, fours burn, hands refill, the next round opens or the deal is over.
func settle() -> Array:
	if phase != "reveal":
		return []
	var loser: int = reveal["loser"]
	var checker: int = reveal["checker"]
	var truth: bool = reveal["truth"]
	# Who has already laid the last card leaves before the one whose pile burns up now.
	var first_out := last if hands[last].is_empty() else opener
	var events: Array = [_private({"t": "collect", "seat": loser, "count": pile.size()}, pile)]
	hands[loser].append_array(pile)
	_burn(loser, events)
	_clear_cloth()
	_draw(opener, events)
	for seat: int in [first_out, other(first_out)]:
		if hands[seat].is_empty() and deck.is_empty() and exits[seat] == 0:
			exits[seat] = maxi(exits[0], exits[1]) + 1
			_note({"t": "out", "seat": seat, "count": exits[seat]}, events)
	_round += 1
	if burned().size() == cfg.ranks.size():
		phase = "done"
		events.append({"t": "done", "seat": -1})
		return events
	phase = "open"
	actor = other(checker) if truth else checker
	if hands[actor].is_empty():
		actor = other(actor)
	opener = actor
	events.append({"t": "turn", "seat": checker, "to": actor})
	return events


## The last packet emptied its player's hand: the next move can only be a check.
func mandatory() -> bool:
	return phase == "reply" and last >= 0 and hands[last].is_empty()


## The last packet holds a card of another rank.
func packet_lies() -> bool:
	return packet.any(func(card: int) -> bool: return Cards.rank_of(card) != claim)


func finished() -> bool:
	return phase == "done"


## Fewer minuses, then who got rid of the cards earlier (concept/rules.md «Быстрая игра»).
func winner() -> int:
	if minus[PLAYER].size() != minus[MASHA].size():
		return PLAYER if minus[PLAYER].size() < minus[MASHA].size() else MASHA
	if exits[PLAYER] == 0 or exits[MASHA] == 0:
		return PLAYER if exits[PLAYER] > 0 else MASHA
	return PLAYER if exits[PLAYER] < exits[MASHA] else MASHA


func burned() -> Array:
	return minus[PLAYER] + minus[MASHA]


## All that `seat` may know when it moves: no other hand, no deck order.
func seat_view(seat: int) -> Dictionary:
	return {
		"hand": hands[seat].duplicate(), "phase": phase, "claim": claim, "packet": packet.size(), "pile": pile.size(),
		"mandatory": mandatory(), "dead": burned(), "ranks": cfg.ranks.duplicate(),
	}


## The table as the server would send it to the player (server/ts/src/match.ts `viewFor`).
func view() -> Dictionary:
	var seats: Array = []
	var dead: Array = []
	for seat in SEATS:
		seats.append({
			"seat": seat, "id": "lesson_%d" % seat, "name": NAMES[seat], "avatar": AVATARS[seat], "bot": seat != PLAYER,
			"host": false, "connected": true, "away": false, "left": false, "respect": 0, "ready": true, "alive": true,
			"cards": hands[seat].size(), "minus": minus[seat].duplicate(), "out": exits[seat] > 0,
		})
		for rank in minus[seat]:
			dead.append({"rank": rank, "seat": seat})
	var own := hands[PLAYER].duplicate()
	own.sort()
	return {
		"kind": "lesson", "mode": "quick", "fee": 0, "size": SEATS, "timer": 0, "phase": "finished" if finished() else "playing",
		"me": PLAYER, "own": PLAYER, "leave": "free", "deal_no": _deal_no, "seats": seats, "hand": own, "history": history.slice(-HISTORY_SIZE), "result": null,
		"deal": {
			"phase": phase, "deck": deck.size(), "pile": pile.size(), "packets": packets.duplicate(), "packet": packet.size(),
			"claim": claim, "line": said, "actor": actor, "last": last, "opener": opener, "dead": dead, "hand_size": cfg.hand_size, "round": _round,
			"mandatory": mandatory(), "reveal": reveal.duplicate() if phase == "reveal" else null, "turn_total": 0, "turn_left": 0,
		},
	}


static func other(seat: int) -> int:
	return 1 - seat


static func fours_of(cards: Array) -> Array:
	var counts := {}
	for card in cards:
		var rank := Cards.rank_of(card)
		counts[rank] = int(counts.get(rank, 0)) + 1
	return counts.keys().filter(func(rank: int) -> bool: return counts[rank] == FOUR)


func _clear_cloth() -> void:
	pile = []
	packet = []
	packets = []
	last = -1
	claim = -1
	said = ""
	reveal = {}


## Four of a rank leave the hand at once as an open minus.
func _burn(seat: int, events: Array) -> void:
	var fours := fours_of(hands[seat])
	fours.sort()
	for rank: int in fours:
		minus[seat].append(rank)
		hands[seat] = hands[seat].filter(func(card: int) -> bool: return Cards.rank_of(card) != rank)
		_note({"t": "four", "seat": seat, "rank": rank, "count": FOUR}, events)


## The deck is dealt one card at a time in turn from `first` until both hands are full or it is empty;
## a four burns as soon as it forms.
func _draw(first: int, events: Array) -> void:
	var dealt := true
	while dealt:
		dealt = false
		for seat: int in [first, other(first)]:
			if deck.is_empty() or hands[seat].size() >= cfg.hand_size:
				continue
			var card: int = deck.pop_back()
			hands[seat].append(card)
			events.append(_private({"t": "draw", "seat": seat, "count": 1}, [card]))
			_burn(seat, events)
			dealt = true


func _note(event: Dictionary, events: Array) -> void:
	events.append(event)
	history.append(event.duplicate())


## Card faces travel only with the player's own events.
static func _private(event: Dictionary, cards: Array) -> Dictionary:
	if int(event["seat"]) == PLAYER:
		event["cards"] = cards.duplicate()
	return event
