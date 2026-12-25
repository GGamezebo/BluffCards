class_name LessonStage
extends RefCounted

## The puppet table of the lesson: it moves cards as the script says and describes the result the way
## the server does (`view()` + events), so the ordinary table scene plays it. It checks no rules: the
## script is written so that every move is a legal one (`tests/cases/test_lesson_story.gd`).
## Cards are 0..51, rank = card / 4. Seat 0 is the local player; play goes 0 → 1 → 2 → 3.

const PLAYER := 0
const HAND_SIZE := 7
const FOUR := 4
## Moves kept for «История ходов».
const HISTORY_SIZE := 40
## Hurried moves: a hand this small, or this many packets, makes the next player check for sure…
const RUSH_CHECK_HAND := 3
const RUSH_CHECK_PACKETS := 4
## …and from the second packet on it is checked with this chance.
const RUSH_CHECK_CHANCE := 0.4
const RUSH_MOST_CARDS := 3

## [name, portrait id] of the opponents by seat; Masha looks like the lady of `hero.webp`.
const CAST: Array = [["Вы", 0], ["Ира", 25], ["Макс", 2], ["Маша", 52]]

var hands: Array[Array] = [[], [], [], []]
## Ranks burned as fours, by seat.
var minus: Array[Array] = [[], [], [], []]
## The next card to draw is the last one.
var deck: Array = []
var pile: Array = []
var packet: Array = []
var packets: Array = []
var actor: int = 0
var opener: int = 0
var last: int = -1
var claim: int = -1
var phase: String = "open"
var reveal: Dictionary = {}
var finished: bool = false
## The claimant's own words for the last packet ("" = the table shouts the rank).
var said: String = ""
## Public log of the moves, as the server keeps it.
var history: Array = []
var _round: int = 0
var _deal_no: int = 1


## A scene of the script at once: whose cards, whose minuses, what is left in the deck, who opens.
func place(p_hands: Array, p_minus: Array, p_deck: Array, opens: int) -> void:
	for seat in CAST.size():
		hands[seat] = (p_hands[seat] as Array).duplicate()
		minus[seat] = (p_minus[seat] as Array).duplicate()
	deck = p_deck.duplicate()
	_clear_cloth()
	actor = opens
	opener = opens
	_round += 1


## Shuffled cards go out from an untouched deck: the hands of `p_hands`, the rest stays in the deck.
func deal(p_hands: Array, p_deck: Array, opens: int) -> Array:
	place(p_hands, [[], [], [], []], p_deck, opens)
	history = [{"t": "deal", "seat": -1, "count": _deal_no}]
	var events: Array = [{"t": "deal", "seat": -1, "count": _deal_no}]
	for i in CAST.size():
		var seat := (opens + i) % CAST.size()
		events.append(_private({"t": "draw", "seat": seat, "count": hands[seat].size()}, hands[seat]))
	events.append({"t": "turn", "seat": -1, "to": opens})
	return events


## Opens a round (`rank`) or transfers. `line` = what the player says over the portrait.
func play(seat: int, cards: Array, rank: int = -1, line: String = "") -> Array:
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
	actor = (seat + 1) % CAST.size()
	phase = "reply"
	said = line
	history.append({"t": "play", "seat": seat, "count": cards.size(), "rank": claim, "open": opening})
	var move := _private({"t": "play", "seat": seat, "count": cards.size(), "rank": claim, "open": opening}, cards)
	return [move, {"t": "turn", "seat": seat, "to": actor}]


## Opens one card of the last packet. `doubt` = the checker's line before it, `says` = the line of the
## one who takes the pile once the face shows.
func check(seat: int, pick: int, doubt: String = "", says: String = "") -> Array:
	var card: int = packet[pick]
	var truth := Cards.rank_of(card) == claim
	reveal = {"pick": pick, "card": card, "truth": truth, "loser": seat if truth else last, "checker": seat, "rank": claim, "count": pile.size()}
	phase = "reveal"
	history.append({"t": "reveal", "seat": seat, "card": card, "truth": truth, "loser": reveal["loser"]})
	var event := reveal.duplicate()
	event.merge({"t": "reveal", "seat": seat, "doubt": doubt, "says": says})
	return [event]


## The pile goes to the loser, hands refill, the next round opens. With `finish` the game is over here.
func settle(finish: bool = false) -> Array:
	var loser: int = reveal["loser"]
	var checker: int = reveal["checker"]
	var truth: bool = reveal["truth"]
	var events: Array = [_private({"t": "collect", "seat": loser, "count": pile.size()}, pile)]
	hands[loser].append_array(pile)
	_burn(loser)
	_clear_cloth()
	for i in CAST.size():
		var seat := (opener + i) % CAST.size()
		var drawn: Array = []
		while hands[seat].size() < HAND_SIZE and not deck.is_empty():
			var card: int = deck.pop_back()
			hands[seat].append(card)
			drawn.append(card)
			_burn(seat)
		if not drawn.is_empty():
			events.append(_private({"t": "draw", "seat": seat, "count": drawn.size()}, drawn))
	if hands[PLAYER].is_empty() and deck.is_empty():
		events.append({"t": "out", "seat": PLAYER, "count": 1})
	_round += 1
	if finish:
		finished = true
		phase = "done"
		return events
	actor = (checker + (1 if truth else 0)) % CAST.size()
	opener = actor
	events.append({"t": "turn", "seat": checker, "to": actor})
	return events


## Any quick believable move of whoever acts: the game as it runs in fast forward.
func hurry(rng: RandomNumberGenerator) -> Array:
	if phase == "reveal":
		return settle()
	while hands[actor].is_empty() and phase == "open":
		actor = (actor + 1) % CAST.size()
	var hand: Array = hands[actor]
	if phase == "reply" and (hand.size() <= RUSH_CHECK_HAND or packets.size() >= RUSH_CHECK_PACKETS or (packets.size() >= 2 and rng.randf() < RUSH_CHECK_CHANCE)):
		return check(actor, rng.randi() % packet.size())
	var count := clampi(1 + rng.randi() % RUSH_MOST_CARDS, 1, maxi(1, hand.size() - 1))
	return play(actor, hand.slice(0, count), _live_rank(rng))


func burned() -> Array:
	var ranks: Array = []
	for held in minus:
		ranks.append_array(held)
	return ranks


## The table as the server would send it to the player (server/ts/src/match.ts `viewFor`). The burned
## fours show no badges: the mission does not speak about them.
func view() -> Dictionary:
	var seats: Array = []
	var dead: Array = []
	for seat in CAST.size():
		var out: bool = finished and hands[seat].is_empty()
		seats.append({
			"seat": seat, "id": "lesson_%d" % seat, "name": CAST[seat][0], "avatar": CAST[seat][1], "bot": seat != PLAYER,
			"host": false, "connected": true, "away": false, "left": false, "respect": 0, "ready": true, "alive": true,
			"cards": hands[seat].size(), "minus": [], "out": out,
		})
		for rank in minus[seat]:
			dead.append({"rank": rank, "seat": seat})
	var own := hands[PLAYER].duplicate()
	own.sort()
	return {
		"kind": "lesson", "mode": "quick", "fee": 0, "size": CAST.size(), "timer": 0, "phase": "finished" if finished else "playing",
		"me": PLAYER, "own": PLAYER, "leave": "free", "deal_no": _deal_no, "seats": seats, "hand": own, "history": history.slice(-HISTORY_SIZE), "result": null,
		"deal": {
			"phase": phase, "deck": deck.size(), "pile": pile.size(), "packets": packets.duplicate(), "packet": packet.size(),
			"claim": claim, "line": said, "actor": actor, "last": last, "opener": opener, "dead": dead, "hand_size": HAND_SIZE, "round": _round,
			"mandatory": phase == "reply" and last >= 0 and hands[last].is_empty(),
			"reveal": reveal.duplicate() if phase == "reveal" else null, "turn_total": 0, "turn_left": 0,
		},
	}


func _clear_cloth() -> void:
	pile = []
	packet = []
	packets = []
	last = -1
	claim = -1
	said = ""
	reveal = {}
	phase = "open"


## Four of a rank leave the hand as a minus (without an event: only the fast forward makes them).
func _burn(seat: int) -> void:
	for rank in Cards.RANK_COUNT:
		var same := hands[seat].filter(func(card: int) -> bool: return Cards.rank_of(card) == rank)
		if same.size() == FOUR:
			minus[seat].append(rank)
			hands[seat] = hands[seat].filter(func(card: int) -> bool: return Cards.rank_of(card) != rank)


func _live_rank(rng: RandomNumberGenerator) -> int:
	var closed := burned()
	var live := range(Cards.RANK_COUNT).filter(func(rank: int) -> bool: return not closed.has(rank))
	return live[rng.randi() % live.size()]


## Card faces travel only with the player's own events.
static func _private(event: Dictionary, cards: Array) -> Dictionary:
	if int(event["seat"]) == PLAYER:
		event["cards"] = cards.duplicate()
	return event
