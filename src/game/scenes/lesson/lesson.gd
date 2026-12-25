extends IScene

## App/Lesson context, a branch of its own: the first mission (concept/formats.md «Учебная миссия»),
## a short duel against Masha by the real rules with a small deck, no server. It deals (`LessonDuel`),
## moves for Masha (`MashaBot`) and sends the table of its branch (App/Lesson/LessonTable, the
## ordinary table scene) views and events through `MatchEvents`, as the match context does for a
## server table. The player moves freely. Only the first deal and Masha's first lie are set up; the
## rules are told by Masha's comic plates at the moment they first happen, in a couple of words.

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
@export var goal_plate: LessonPlate
@export var win_plate: LessonPlate
@export var lose_plate: LessonPlate
@export_subgroup("First time")
## The player opened Masha's lie / a card of her honest packet / the honest card of a packet with a lie.
@export var caught_her_plate: LessonPlate
@export var she_was_honest_plate: LessonPlate
@export var her_luck_plate: LessonPlate
## Masha opened the player's false card / the honest one of a packet with a lie / a fully honest packet.
@export var caught_you_plate: LessonPlate
@export var lucky_plate: LessonPlate
@export var you_were_honest_plate: LessonPlate
## Masha laid her cards over the player's lie.
@export var bluff_passed_plate: LessonPlate
@export var your_four_plate: LessonPlate
@export var her_four_plate: LessonPlate
## Somebody laid the last cards: they must be checked.
@export var last_card_plate: LessonPlate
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
@export var first_cue: String = "У тебя три короля. Веришь?"
@export var reply_cue: String = "Веришь?"
@export var open_cue: String = "Можно соврать!"
@export var mandatory_cue: String = "Последние проверяют!"
## Each caption shows this many times in the mission.
@export var cue_times: int = 2
@export var doubt_line: String = "Не верю!"
@export var her_lie_line: String = "Попалась!"
@export var your_truth_line: String = "Правда?!"
## Under the last plate when the minuses are equal.
@export var win_tie_text: String = "Поровну! Но твои карты кончились раньше."
@export var lose_tie_text: String = "Поровну! Но мои карты кончились раньше."
@export_group("Pace")
## The first plate waits this long, so the loading screen is gone.
@export var opening_pause_sec: float = 0.35
## Masha thinks this long before a move.
@export var think_sec: float = 0.45
## The table's shows (a four, an opened card, a doubt) run this much faster than in a real game.
@export var table_pace: float = 1.7
## The end of the deal stays in sight before the last plate.
@export var ending_sec: float = 0.5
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
## Plates and captions already shown, with their counts.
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
		var main := await _speak(win_plate if won else lose_plate, score, why)
		if won or not main:
			_leave("lesson_quick" if main else "")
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
	var answer := await _ask(_cue())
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
	await _lay(MASHA, move["cards"], move["rank"], move.get("line", ""))
	if bluffed:
		await _tell(bluff_passed_plate)


func _staged_lie() -> Dictionary:
	var other_cards: Array = _duel.hands[MASHA].filter(func(card: int) -> bool: return Cards.rank_of(card) != first_lie_rank)
	return {"cards": other_cards.slice(0, first_lie_count), "rank": first_lie_rank, "line": first_lie_line}


func _lay(seat: int, cards: Array, rank: int, line: String = "") -> void:
	_log.info("play", {"seat": seat, "count": cards.size(), "rank": rank, "phase": _duel.phase})
	await _show(_duel.play(seat, cards, rank, line))
	if _duel.mandatory():
		await _tell(last_card_plate)


## Opens a card, tells what it means the first time, and settles the round.
func _check(seat: int, pick: int) -> void:
	var lies := _duel.packet_lies()
	var truth := Cards.rank_of(_duel.packet[pick]) == _duel.claim
	var hers := seat == MASHA
	var says := (your_truth_line if truth else "") if hers else ("" if truth else her_lie_line)
	_log.info("check", {"seat": seat, "truth": truth, "pile": _duel.pile.size()})
	await _show(_duel.check(seat, pick, doubt_line if hers else "", says))
	if not hers:
		await _tell(caught_her_plate if not truth else (her_luck_plate if lies else she_was_honest_plate))
	elif not truth:
		await _tell(caught_you_plate)
	else:
		await _tell(lucky_plate if lies else you_were_honest_plate)
	var fours := [_duel.minus[PLAYER].size(), _duel.minus[MASHA].size()]
	await _show(_duel.settle())
	if _duel.finished():
		return
	var yours: int = _duel.minus[PLAYER].size() - fours[PLAYER]
	var hers_now: int = _duel.minus[MASHA].size() - fours[MASHA]
	if yours + hers_now > 0 and _first_times("four", 1):
		await _speak(your_four_plate if yours > 0 else her_four_plate, "−%d" % (yours if yours > 0 else hers_now))


# ------------------------------------------------------------------ directing

## A rule in Masha's words, only the first time it works.
func _tell(content: LessonPlate) -> void:
	if _first_times(content, 1):
		await _speak(content)


## Masha's comic plate; true = its main button.
func _speak(content: LessonPlate, burst: String = "", text: String = "") -> bool:
	_log.info("plate", {"title": content.title})
	plate.open(content, burst, text)
	var main: bool = await plate.ev_closed
	await _still_on()
	return main


## A caption for the player's move while it is still new.
func _cue() -> String:
	if _staged_reply():
		return first_cue
	var cue := open_cue
	if _duel.mandatory():
		cue = mandatory_cue
	elif _duel.phase == "reply":
		cue = reply_cue
	return cue if _first_times(cue, cue_times) else ""


## The answer to the prepared lie: the very first move of the player.
func _staged_reply() -> bool:
	return _duel.said == first_lie_line and _first_times(first_cue, 1)


func _first_times(what: Variant, times: int) -> bool:
	_shown[what] = int(_shown.get(what, 0)) + 1
	return _shown[what] <= times


## The table plays `events` up to the new state of the deal.
func _show(events: Array, cue: String = "") -> void:
	var view := _view(cue)
	_table_idle = false
	table_view.set_view(view)
	match_events.ev_view.emit(view, events)
	await _table_ready()


func _ask(cue: String) -> Dictionary:
	_answer = {}
	_asking = true
	await _show([], cue)
	# A quick player answers before the table reports that it is idle.
	while _answer.is_empty():
		await ev_answered
	await _still_on()
	return _answer


func _view(cue: String = "") -> Dictionary:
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
