extends IScene

## App/Lesson context, a branch of its own: the staged first mission (concept/formats.md «Учебная
## миссия»). A fixed play, no server: it moves the puppets of `LessonStage`, sends the table of its
## branch (App/Lesson/LessonTable, the ordinary table scene) their views and events through
## `MatchEvents`, as the match context does for a server table, and waits for the player's one
## expected move. Between the acts Masha speaks from comic plates, and the middle of the game
## runs past in a real fast forward: hurried moves at the table under a racing clock.
## The whole script is `_perform()`, top to bottom.

## The player's expected move has come (`{"index"}` or `{"cards", "rank"}`).
signal ev_answered(payload: Dictionary)
## The table has played everything (own signal: a stopped script must not hang on a shared resource).
signal _ev_idle
## Never emitted: a script that awaits it stops for good (the lesson was left).
signal _ev_never

@export var match_events: MatchEvents
@export var online_events: OnlineEvents
@export var table_view: TableView
@export var log_settings: LogSettings
@export var plate: ComicPlate
@export var time_lapse: TimeLapse
@export var sfx: SfxPlayer
## Masha's plates in the order of the script.
@export_group("Plates")
@export var goal_plate: LessonPlate
@export var big_lie_plate: LessonPlate
@export var luck_plate: LessonPlate
@export var finale_plate: LessonPlate
@export var taste_plate: LessonPlate
@export_group("Sounds")
@export var plate_cue: SfxCue
@export var tick_cue: SfxCue
@export var arrival_cue: SfxCue
@export_group("Pace")
## The first plate waits this long, so the loading screen is gone.
@export var opening_pause_sec: float = 0.35
## An opponent thinks this long before a move.
@export var think_sec: float = 0.75
## A rule in the caption (who takes the cards, the last card) stays readable this long.
@export var rule_sec: float = 1.7
## Seed of the hurried moves: the same fast forward every time.
@export var rush_seed: int = 11

const MASHA := 3
const IRA := 1
const KINGS := 11
const ACES := 12
const JACKS := 9

## Act one. Masha's three «kings» hold no king: any opened card catches her.
const FIRST_HANDS: Array = [
	[36, 6, 14, 15, 29, 45, 48],
	[0, 9, 18, 26, 33, 42, 47],
	[2, 8, 21, 27, 35, 40, 51],
	[1, 22, 30, 5, 17, 41, 50],
]
## Drawn from the end: the player refills with the last five.
const FIRST_DECK: Array = [3, 4, 7, 11, 12, 13, 16, 20, 23, 25, 28, 31, 32, 37, 38, 39, 44, 46, 49, 24, 43, 34, 19, 10]
const MASHA_KINGS: Array = [1, 22, 30]
const REAL_JACK := 36
const FIVE_JACKS: Array = [36, 6, 14, 15, 29]

## The finale: no deck, six ranks burned, none of them by the player.
const LAST_HANDS: Array = [
	[8, 9, 23, 41, 46, 48],
	[10, 37, 22, 19, 39],
	[49, 17, 42, 11, 20, 43, 51],
	[16, 36, 21, 40, 45, 18, 38, 44, 47, 50],
]
const LAST_MINUS: Array = [[], [0, 1], [3, 6], [7, 8]]
const FIRST_BLUFF: Array = [8, 9]
const SECOND_BLUFF: Array = [23, 41, 46]
const TRUE_ACE: Array = [48]

var _listener := EventListener.new()
var _log: LogChannel
var _stage := LessonStage.new()
var _rng := RandomNumberGenerator.new()
## What the player is asked for now (`TableView.lesson`).
var _task: Dictionary = {}
var _table_idle: bool = false
var _over: bool = false


func initialize(_data: Dictionary) -> void:
	_log = LogChannel.new("lesson", log_settings)
	_listener.add(match_events.ev_table_idle, _on_table_idle)
	_listener.add(match_events.ev_intent, _on_intent)
	_listener.add(match_events.ev_leave, _leave)
	_listener.add(plate.ev_shown, sfx.play.bind(plate_cue))
	_listener.add(time_lapse.ev_tick, func(step: int) -> void: sfx.play(tick_cue, step))
	_listener.add(time_lapse.ev_arrived, sfx.play.bind(arrival_cue))
	_rng.seed = rush_seed
	_stage.place([[], [], [], []], [[], [], [], []], range(52), MASHA)
	table_view.entrance_events.clear()
	table_view.set_view(_stage.view())
	_log.info("open")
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
		time_lapse.abort()


# ------------------------------------------------------------------ the script

func _perform() -> void:
	await _wait(opening_pause_sec)
	await _table_ready()
	await _speak(goal_plate)

	# Masha lies under the player's nose.
	await _show(_stage.deal(FIRST_HANDS, FIRST_DECK, MASHA))
	await _bot(MASHA_KINGS, "Три короля!", KINGS)
	var pick := int((await _ask({"cue": "Три короля? Открой любую карту!", "check": true}))["index"])
	await _show(_stage.check(LessonStage.PLAYER, pick, "", "Попалась!"), {"cue": "Соврала — забирай все карты!"})
	await _wait(rule_sec)
	await _show(_stage.settle())

	# The big lie that turns out true.
	await _speak(big_lie_plate)
	var five: Array = (await _ask({"cue": "Клади пять карт: «Пять валетов!»", "cards": FIVE_JACKS, "ranks": [JACKS]}))["cards"]
	await _show(_stage.play(LessonStage.PLAYER, five, JACKS))
	await _show(_stage.check(IRA, _stage.packet.find(REAL_JACK), "Пять валетов? Такого не бывает!", "Валет?!"), {"cue": "Правда! Все карты забирает Ира"})
	await _wait(rule_sec)
	await _show(_stage.settle())
	await _speak(luck_plate)

	await _fast_forward()
	await _speak(finale_plate)

	# Two rounds of bluff, the pile grows.
	await _bot([16, 36], "Два туза!", ACES)
	await _transfer(FIRST_BLUFF, "Переводи! Клади два «туза»")
	await _bot([10, 37], "Ещё два!")
	await _bot([49], "И мой туз!")
	await _bot([21, 40], "Ещё пара!")
	await _transfer(SECOND_BLUFF, "Ещё круг! Клади три «туза»")
	await _bot([22], "Допустим…")
	await _bot([17, 42], "И я добавлю!")
	await _bot([45], "Ну и стопка!")

	# The last card is honest, and it must be checked.
	await _transfer(TRUE_ACE, "Последняя карта — честный туз!")
	await _show([], {"cue": "Последнюю проверяют всегда!"})
	await _wait(rule_sec)
	await _show(_stage.check(IRA, 0, "Придётся открыть…", "Настоящий?!"))
	await _show(_stage.settle(true))
	_log.info("won")
	online_events.ev_lesson_done.emit()
	_leave("lesson_quick" if await _speak(taste_plate) else "")


# ------------------------------------------------------------------ directing

func _bot(cards: Array, line: String, rank: int = -1) -> void:
	await _wait(think_sec)
	await _show(_stage.play(_stage.actor, cards, rank, line))


func _transfer(cards: Array, cue: String) -> void:
	var sent: Array = (await _ask({"cue": cue, "cards": cards}))["cards"]
	await _show(_stage.play(LessonStage.PLAYER, sent))


## Masha's comic plate; true = its main button.
func _speak(content: LessonPlate) -> bool:
	_log.info("plate", {"title": content.title})
	plate.open(content)
	var main: bool = await plate.ev_closed
	await _still_on()
	return main


## The table plays `events` up to the new state of the stage; `task` = what it shows and allows then.
func _show(events: Array, task: Dictionary = {}) -> void:
	_task = task
	var view := _stage.view()
	view["lesson"] = task.duplicate()
	_table_idle = false
	table_view.set_view(view)
	match_events.ev_view.emit(view, events)
	await _table_ready()


func _ask(task: Dictionary) -> Dictionary:
	await _show([], task)
	var answer: Dictionary = await ev_answered
	await _still_on()
	return answer


## The rest of the evening: the game goes on by itself, faster and faster, while the clock runs to
## midnight; the flash of the arrival hides the cut to the finale.
func _fast_forward() -> void:
	_log.info("fast_forward")
	var rush := {"rush": true}
	await _show([], rush)
	time_lapse.play()
	while time_lapse.feeding():
		await _show(_stage.hurry(_rng), rush)
	time_lapse.arrive()
	await time_lapse.ev_cut
	await _still_on()
	_stage.place(LAST_HANDS, LAST_MINUS, [], MASHA)
	await _show([], rush)
	await time_lapse.ev_done
	await _still_on()
	# The bars are off the screen: the table's own panels come back.
	await _show([])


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
	match op:
		MatchOps.REACT:
			match_events.ev_reaction.emit({"seat": LessonStage.PLAYER, "kind": payload.get("kind"), "id": payload.get("id"), "target": payload.get("target", -1)})
		MatchOps.CHECK when _task.get("check", false):
			_answer(payload)
		MatchOps.PLAY when _fits(payload):
			_answer(payload)
		MatchOps.CHECK, MatchOps.PLAY:
			_log.warn("unexpected_move", {"op": op})
			match_events.ev_error.emit("lesson_move")


func _answer(payload: Dictionary) -> void:
	_log.info("answer", {"cards": (payload.get("cards", []) as Array).size(), "pick": payload.get("index", -1)})
	_task = {}
	ev_answered.emit(payload)


## Exactly the cards of the script, and its rank when the player opens.
func _fits(payload: Dictionary) -> bool:
	var wanted: Array = _task.get("cards", [])
	var sent: Array = payload.get("cards", [])
	if wanted.is_empty() or sent.size() != wanted.size() or not wanted.all(sent.has):
		return false
	var ranks: Array = _task.get("ranks", [])
	return ranks.is_empty() or ranks.has(int(payload.get("rank", -1)))


func _leave(window: String) -> void:
	if _over:
		return
	_log.info("leave", {"window": window, "won": _stage.finished})
	add_event("ev.open_menu", {"window": window})
