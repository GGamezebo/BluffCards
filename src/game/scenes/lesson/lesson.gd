extends IScene

## App/Lesson context, a branch of its own: the first mission (concept/formats.md «Учебная миссия»),
## a short duel against Masha by the real rules with a small deck, no server. It deals (`LessonDuel`),
## moves for Masha (`MashaBot`) and sends the table of its branch (App/Lesson/LessonTable, the
## ordinary table scene) views and events through `MatchEvents`, as the match context does for a
## server table. The player moves freely. Only the first deal and Masha's first lie are set up; the
## rules are told by Masha: short phrases over the cloth say what the player can do, the first time one
## by one with a light on what they are about, and comic plates tell what has just happened.

## The player has moved, and the rules allow it (`_answer`).
signal ev_answered
## The table has played everything (own signal: a stopped script must not hang on a shared resource).
signal _ev_idle
## Never emitted: a script that awaits it stops for good (the lesson was left).
signal _ev_never

@export var match_events: MatchEvents
@export var online_events: OnlineEvents
@export var table_view: TableView
@export var log_settings: LogSettings
@export var plate: ComicPlate
@export var sfx: SfxPlayer
@export var duel_config: LessonDuelConfig
@export_group("Plates")
@export var goal_plate: ComicPlateContent
@export var win_plate: ComicPlateContent
@export var lose_plate: ComicPlateContent
@export_subgroup("First time")
## The player opened Masha's lie / a card of her honest packet / the honest card of a packet with a lie.
@export var caught_her_plate: ComicPlateContent
@export var she_was_honest_plate: ComicPlateContent
@export var her_luck_plate: ComicPlateContent
## Masha opened the player's false card / the honest one of a packet with a lie / a fully honest packet.
@export var caught_you_plate: ComicPlateContent
@export var lucky_plate: ComicPlateContent
@export var you_were_honest_plate: ComicPlateContent
## Masha laid her cards over the player's lie.
@export var bluff_passed_plate: ComicPlateContent
@export var your_four_plate: ComicPlateContent
@export var her_four_plate: ComicPlateContent
## Somebody laid the last cards: they must be checked.
@export var last_card_plate: ComicPlateContent
@export_group("Sounds")
@export var plate_cue: SfxCue
@export_group("First deal")
## The player surely gets these cards…
@export var first_cards: Array[int] = [44, 45, 46]
## …and Masha names this rank, for this many cards that are nothing of the kind.
@export var first_lie_rank: int = 11
@export var first_lie_count: int = 2
@export var first_lie_line: String = "Два короля!"
@export_group("Words")
## Masha's phrases over the cloth: `text`, `light` = what it is about ("packet", "hand", "picker",
## "" = the whole table) and `at` = where it pops up and stays: by one of these, "aside" = small beside
## her portrait, "" = under her nameplate. `{rank}` = the claimed rank («королей»).
## The answer to the first lie, the very first choice of the player (the hand lights the kings).
@export var first_steps: Array[Dictionary] = [
	{"text": "Веришь, что там короли?", "light": "packet", "at": ""},
	{"text": "Не веришь?\nОткрой\nкарту!", "light": "packet", "at": "packet"},
	{"text": "Веришь? Подкинь королей!", "light": "hand", "at": "hand"},
	{"text": "Открой карту\nили подкинь\nкоролей", "light": "", "at": "aside"},
]
## The first time the player opens a round.
@export var open_steps: Array[Dictionary] = [
	{"text": "Твой ход! Выбери карты", "light": "hand", "at": "hand"},
	{"text": "и назови.\nМожно соврать!", "light": "picker", "at": "picker"},
	{"text": "Выбери карты\nи назови.\nМожно соврать!", "light": "", "at": "aside"},
]
## Later turns, one phrase each, then silence.
@export var open_cues: Array[String] = ["Выбери карты и назови. Можно соврать!"]
@export var reply_cues: Array[String] = [
	"Веришь? Подкинь {rank}. Нет? Открой!",
	"Подкинуть можно что угодно. Соври!",
	"Веришь — подкинь. Нет — открой карту!",
]
@export var mandatory_cues: Array[String] = ["Это мои последние карты. Открой одну!", "Последние карты. Открой одну!"]
@export var doubt_line: String = "Не верю!"
@export var her_lie_line: String = "Попалась!"
@export var your_truth_line: String = "Правда?!"
## What the player's lie went for, under the plate about it: `{rank}` = «король», «короли».
@export var bluff_text: String = "А я поверила, что это {rank}"
## On the plate about a four, after its cards.
@export var four_sum: String = "= −1"
## Under the last plate when the minuses are equal.
@export var win_tie_text: String = "Поровну! Но твои карты кончились раньше. Ещё партию?"
@export var lose_tie_text: String = "Поровну! Но мои карты кончились раньше. Ещё партию?"
@export_group("Pace")
## The first plate waits this long, so the loading screen is gone.
@export var opening_pause_sec: float = 0.35
## Masha thinks this long before a move.
@export var think_sec: float = 0.45
## The table's shows (a four, an opened card, a doubt) run this much faster than in a real game.
@export var table_pace: float = 1.7
## The end of the deal stays in sight before the last plate.
@export var ending_sec: float = 0.5
## A plate shows at most this many cards of a packet.
@export var plate_cards: int = 5
## Seed of the shuffles and of Masha's choices, 0 = a new one every time.
@export var game_seed: int = 0

const PLAYER := LessonDuel.PLAYER
const MASHA := LessonDuel.MASHA

var _listener := EventListener.new()
var _log: LogChannel
var _duel: LessonDuel
var _rng := RandomNumberGenerator.new()
## The player may move now.
var _asking: bool = false
## The move: `{"index"}` or `{"cards", "rank"}`.
var _answer: Dictionary = {}
## Masha opens with the prepared lie.
var _staged: bool = false
## Plates and phrases already shown, with their counts.
var _shown: Dictionary = {}
var _table_idle: bool = false
var _over: bool = false


func initialize(_data: Dictionary) -> void:
	_log = LogChannel.new("lesson", log_settings)
	_listener.add(match_events.ev_table_idle, _on_table_idle)
	_listener.add(match_events.ev_intent, _on_intent)
	_listener.add(match_events.ev_leave, _leave)
	_listener.add(plate.ev_shown, sfx.play.bind(plate_cue))
	if game_seed == 0:
		_rng.randomize()
	else:
		_rng.seed = game_seed
	_duel = LessonDuel.new(duel_config)
	table_view.entrance_events.clear()
	table_view.set_view(_view())
	_log.info("open", {"seed": _rng.seed})
	_perform()


func deinit() -> void:
	_over = true
	_listener.deinit()
	_log.info("close")
	super.deinit()


## A real table takes over (an accepted invite): the play stops before the match writes its views.
func on_event(event_name: String, _data: Dictionary) -> void:
	if event_name == "ev.join_match":
		_over = true
		_listener.deinit()


# ------------------------------------------------------------------ the mission

func _perform() -> void:
	await _wait(opening_pause_sec)
	await _table_ready()
	await _speak(goal_plate)
	_staged = true
	var opens := MASHA
	while true:
		await _play_deal(opens)
		online_events.ev_lesson_done.emit()
		await _wait(ending_sec)
		var won := _duel.winner() == PLAYER
		var score := "%d : %d" % [_duel.minus[PLAYER].size(), _duel.minus[MASHA].size()]
		var tie := _duel.minus[PLAYER].size() == _duel.minus[MASHA].size()
		var why := (win_tie_text if won else lose_tie_text) if tie else ""
		match await _speak(win_plate if won else lose_plate, {"burst": score, "text": why}):
			ComicPlate.Choice.SECOND:
				_leave("lesson_quick")
				return
			ComicPlate.Choice.THIRD:
				_leave("")
				return
		opens = LessonDuel.other(opens)


func _play_deal(opens: int) -> void:
	var sure: Array = first_cards if _staged else []
	await _show(_duel.start(_duel.shuffled_deck(_rng, opens, sure), opens))
	while not _duel.finished():
		if _duel.actor == PLAYER:
			await _player_move()
		else:
			await _masha_move()
		_staged = false
	_log.info("deal_over", {"winner": _duel.winner(), "minus": _duel.minus[PLAYER].size(), "her_minus": _duel.minus[MASHA].size()})


func _player_move() -> void:
	var answer := await _ask(_phrases())
	if answer.has("index"):
		await _check(PLAYER, int(answer["index"]))
	else:
		await _lay(PLAYER, _ints(answer["cards"]), int(answer.get("rank", -1)))


func _masha_move() -> void:
	await _wait(think_sec)
	var move := _staged_lie() if _staged else MashaBot.decide(_duel.seat_view(MASHA), duel_config, _rng)
	if move.has("pick"):
		await _check(MASHA, move["pick"])
		return
	var bluffed := _duel.phase == "reply" and _duel.packet_lies()
	var bluff := _bluff() if bluffed else {}
	await _lay(MASHA, move["cards"], move["rank"], move.get("line", ""))
	if bluffed:
		await _tell(bluff_passed_plate, bluff)


func _staged_lie() -> Dictionary:
	var other_cards: Array = _duel.hands[MASHA].filter(func(card: int) -> bool: return Cards.rank_of(card) != first_lie_rank)
	return {"cards": other_cards.slice(0, first_lie_count), "rank": first_lie_rank, "line": first_lie_line}


func _lay(seat: int, cards: Array, rank: int, line: String = "") -> void:
	_log.info("play", {"seat": seat, "count": cards.size(), "rank": rank, "phase": _duel.phase})
	await _show(_duel.play(seat, cards, rank, line))
	if _duel.mandatory():
		await _tell(last_card_plate, {"cards": _opened_packet(-1)})


## Opens a card, tells what it means the first time, and settles the round.
func _check(seat: int, pick: int) -> void:
	var lies := _duel.packet_lies()
	var truth := Cards.rank_of(_duel.packet[pick]) == _duel.claim
	var hers := seat == MASHA
	var says := (your_truth_line if truth else "") if hers else ("" if truth else her_lie_line)
	_log.info("check", {"seat": seat, "truth": truth, "pile": _duel.pile.size()})
	await _show(_duel.check(seat, pick, doubt_line if hers else "", says))
	var opened := {"cards": _opened_packet(pick)}
	if not hers:
		await _tell(caught_her_plate if not truth else (her_luck_plate if lies else she_was_honest_plate), opened)
	elif not truth:
		await _tell(caught_you_plate, opened)
	else:
		await _tell(lucky_plate if lies else you_were_honest_plate, opened)
	var fours := [_duel.minus[PLAYER].size(), _duel.minus[MASHA].size()]
	await _show(_duel.settle())
	if _duel.finished():
		return
	for taker: int in [PLAYER, MASHA]:
		if _duel.minus[taker].size() > fours[taker] and _first_times("four", 1):
			var rank: int = _duel.minus[taker].back()
			await _speak(your_four_plate if taker == PLAYER else her_four_plate,
				{"cards": _faces(range(rank * LessonDuel.FOUR, (rank + 1) * LessonDuel.FOUR)), "sum": four_sum})


# ------------------------------------------------------------------ directing

## A rule in Masha's words, only the first time it works.
func _tell(content: ComicPlateContent, extras: Dictionary = {}) -> void:
	if _first_times(content, 1):
		await _speak(content, extras)


## Masha's comic plate (`extras`: see `ComicPlate.open`); returns the button (`ComicPlate.Choice`).
func _speak(content: ComicPlateContent, extras: Dictionary = {}) -> int:
	_log.info("plate", {"title": content.title})
	plate.open(content, extras)
	var choice: int = await plate.ev_closed
	await _still_on()
	return choice


## The lie that Masha has just believed: what it really was and what the player called it.
func _bluff() -> Dictionary:
	var words: String = Cards.NOUNS[_duel.claim][0] if _duel.packet.size() == 1 else Cards.PLURALS[_duel.claim]
	return {"cards": _faces(_duel.packet), "text": bluff_text.replace("{rank}", words)}


## Cards of a plate, face up.
func _faces(cards: Array) -> Array:
	return cards.slice(0, plate_cards).map(func(card: int) -> Dictionary: return {"card": card})


## The packet as it lies on the cloth: the opened card face up, the others with the claimed rank.
func _opened_packet(pick: int) -> Array:
	var out: Array = []
	var from := clampi(pick - 2, 0, maxi(0, _duel.packet.size() - plate_cards))
	for i in range(from, mini(_duel.packet.size(), from + plate_cards)):
		out.append({"card": _duel.packet[i]} if i == pick else {"claim": _duel.claim})
	return out


## What Masha says over the cloth while the player may move: step by step the first time.
func _phrases() -> Array:
	if _duel.said == first_lie_line and _first_times("first", 1):
		return first_steps.map(func(step: Dictionary) -> Dictionary: return step.merged({"rank": _duel.claim}))
	if _duel.mandatory():
		return _next_cue("mandatory", mandatory_cues)
	if _duel.phase == "reply":
		return _next_cue("reply", reply_cues)
	return open_steps if _first_times("open_steps", 1) else _next_cue("open", open_cues)


## The next of these phrases, [] once all are said.
func _next_cue(key: String, cues: Array[String]) -> Array:
	if not _first_times(key, cues.size()):
		return []
	return [{"text": cues[int(_shown[key]) - 1].replace("{rank}", Cards.plural(_duel.claim)), "light": ""}]


func _first_times(what: Variant, times: int) -> bool:
	_shown[what] = int(_shown.get(what, 0)) + 1
	return _shown[what] <= times


## The table plays `events` up to the new state of the deal.
func _show(events: Array, cue: Array = []) -> void:
	var view := _view(cue)
	_table_idle = false
	table_view.set_view(view)
	match_events.ev_view.emit(view, events)
	await _table_ready()


func _ask(cue: Array) -> Dictionary:
	_answer = {}
	_asking = true
	await _show([], cue)
	# A quick player answers before the table reports that it is idle.
	while _answer.is_empty():
		await ev_answered
	await _still_on()
	return _answer


func _view(cue: Array = []) -> Dictionary:
	var view := _duel.view()
	view["lesson"] = {"ask": _asking, "cue": cue, "ranks": duel_config.ranks.duplicate(), "pace": table_pace}
	return view


func _table_ready() -> void:
	# Alone (F6) there is no table to wait for.
	while not _table_idle and not _is_isolated_run():
		await _ev_idle
	await _still_on()


func _wait(sec: float) -> void:
	# A tween dies with this node, so a left lesson never resumes.
	var pause := create_tween()
	pause.tween_interval(sec)
	await pause.finished
	await _still_on()


## The script ends here once the lesson is left.
func _still_on() -> void:
	if _over:
		await _ev_never


func _on_table_idle() -> void:
	_table_idle = true
	_ev_idle.emit()


# ------------------------------------------------------------------ the player

func _on_intent(op: int, payload: Dictionary) -> void:
	if op == MatchOps.REACT:
		match_events.ev_reaction.emit({"seat": PLAYER, "kind": payload.get("kind"), "id": payload.get("id"), "target": payload.get("target", -1)})
		return
	if op != MatchOps.CHECK and op != MatchOps.PLAY:
		return
	var error := "not_your_turn"
	if _asking:
		if op == MatchOps.CHECK:
			error = _duel.check_error(PLAYER, int(payload.get("index", -1)))
		else:
			error = _duel.play_error(PLAYER, _ints(payload.get("cards", [])), int(payload.get("rank", -1)))
	if not error.is_empty():
		_log.warn("refused", {"op": op, "error": error})
		match_events.ev_error.emit(error)
		return
	_asking = false
	_answer = payload
	ev_answered.emit()


static func _ints(values: Array) -> Array:
	return values.map(func(value: Variant) -> int: return int(value))


func _leave(window: String) -> void:
	if _over:
		return
	_log.info("leave", {"window": window, "finished": _duel.finished()})
	add_event("ev.open_menu", {"window": window})
