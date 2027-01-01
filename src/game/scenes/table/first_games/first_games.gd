class_name FirstGames
extends Control

## A new player's help at a real table (public quick games only), gone after two finished games
## (`completed_games` of the server view). On the player's turn two speech clouds pop one after another,
## each with a flare of the light under what it is about: «Проверь карту» … «или переведи», «Выбери
## карты» … «и назови», a few times per game. In the very first game Masha also bursts in with comic
## plates: seconds per move, a collected four. It never blocks a move: a player who acts sends the
## clouds away. The table says what is going on (`hint`, `tell_*`), reads `light` and lights its cards.

## The light moves on to the next thing, or goes back to normal.
signal ev_step
## Masha's plate slams in / is gone.
signal ev_spoke
signal ev_silent

## Help ends after this many finished games; Masha comes only in the first one.
const GAMES := 2
const REPLY := "reply"
const CHECK := "check"
const OPEN := "open"
const PACKET := "packet"
const HAND := "hand"
const PICKER := "picker"

@export_group("Nodes")
## A cloud per step of a hint.
@export var clouds: Array[HintCloud] = []
@export var plate: ComicPlate
@export_group("Hints")
## Steps of a hint: `text`, and `light` = what flares under it ("packet", "hand", "picker"). A line
## break is used only where the cloud stands beside its thing (landscape).
@export var reply_steps: Array[Dictionary] = [
	{"text": "Проверь карту", "light": PACKET},
	{"text": "или переведи", "light": HAND},
]
## The last cards of a player: they can only be checked.
@export var check_steps: Array[Dictionary] = [{"text": "Проверь карту!", "light": PACKET}]
@export var open_steps: Array[Dictionary] = [
	{"text": "Выбери карты", "light": HAND},
	{"text": "и назови.\nМожно соврать!", "light": PICKER},
]
## Each hint shows at most this many times per game.
@export var shows_per_game: int = 3
@export_group("Pace")
## The turn settles this long before the first cloud.
@export var start_sec: float = 0.25
## A flare lasts this long, then the next one takes over.
@export var flare_sec: float = 1.7
## The clouds stay this long after the last flare.
@export var stay_sec: float = 2.6
@export_group("Place")
## Free space between the tip of a tail and its thing, and between a cloud and the screen's side.
@export var tip_gap: float = 6.0
@export var side_gap: float = 14.0
## Landscape: the packet's cloud points at this height of it.
@export_range(0.0, 1.0) var beside_height: float = 0.28
@export_group("Masha")
## `{time}` = «20 секунд».
@export var time_plate: ComicPlateContent
@export var own_four_plate: ComicPlateContent
@export var their_four_plate: ComicPlateContent
@export var time_picture: PackedScene
## After the four cards of a plate.
@export var four_sum: String = "= −1"
## The table shows itself this long before the first plate.
@export var plate_delay_sec: float = 0.35

var _done: int = GAMES
## Shows of every hint and plate in this game.
var _shown: Dictionary = {}
## The turn and the hint that belong to the clouds; `_begun` = they have popped in this turn.
var _turn: String = ""
var _kind: String = ""
var _begun: bool = false
var _steps: Array[Dictionary] = []
var _index: int = -1
var _pace: Tween
var _wide: bool = false
var _talking: bool = false
## Plates waiting for their turn ({content, extras, delay}) and whether the table is covered now.
var _plates: Array[Dictionary] = []
var _held: bool = false


func _ready() -> void:
	plate.ev_shown.connect(ev_spoke.emit)
	plate.ev_closed.connect(func(_choice: int) -> void:
		_talking = false
		ev_silent.emit()
		_next_plate())


## Finished games of the player of this view; `GAMES` = no help (a veteran, a tournament, a friends
## room, the mission, a watcher).
static func games_done(view: Dictionary) -> int:
	if str(view.get("kind", "public")) != "public" or str(view.get("mode", "quick")) != "quick" or int(view.get("me", -1)) < 0:
		return GAMES
	return clampi(int(view.get("completed_games", GAMES)), 0, GAMES)


func set_view(view: Dictionary) -> void:
	_done = games_done(view)
	# A plate still waiting for a card to close is about a game that is over now.
	if str(view.get("phase", "playing")) != "playing":
		_forget_plates()


# ------------------------------------------------------------------ hints

## The player's moment: which hint fits it ("" = none now), the turn it belongs to, and how far the
## player has got with it (chosen cards, named rank).
func hint(kind: String, turn: String, chosen: int, claim: int) -> void:
	if kind.is_empty() or _done >= GAMES or _talking:
		_drop()
		return
	var opening := kind == OPEN
	if claim >= 0 or (chosen > 0 and not opening):
		_drop()
		return
	if turn != _turn or kind != _kind:
		_drop()
		_turn = turn
		_kind = kind
		_begun = false
	if _steps.is_empty():
		# A hint cut short before its first cloud (cards took off) may still come in this turn.
		if not _begun and int(_shown.get(kind, 0)) < shows_per_game:
			_start(_steps_of(kind), 1 if chosen > 0 else 0)
	elif chosen > 0 and _index <= 0:
		# The cards are chosen: on to their name.
		clouds[0].fade()
		_go_on(1)


## What flares now, "" = every light is normal.
func light() -> String:
	return str(_steps[_index]["light"]) if _index >= 0 and _index < _steps.size() else ""


## Where the things are on screen: the packet, the picker and the hand (global rects); `floor_y` = the
## lowest edge of what lies over the hand. `wide` = the packet's and the picker's clouds stand beside
## them, left of `right`; otherwise over them.
func place(spots: Dictionary, floor_y: float, wide: bool, right: float) -> void:
	if _steps.is_empty():
		return
	_wide = wide
	for i in _steps.size():
		var what := str(_steps[i]["light"])
		var spot: Rect2 = spots.get(what, Rect2())
		if spot.has_area():
			_place_cloud(clouds[i], spot, what == HAND, floor_y, right)


func _place_cloud(cloud: HintCloud, spot: Rect2, over_hand: bool, floor_y: float, right: float) -> void:
	var box := Rect2(spot.position - global_position, spot.size)
	var end := right - global_position.x - side_gap
	if over_hand:
		cloud.stand_over_hand(box, floor_y - global_position.y, tip_gap, side_gap, end)
	elif _wide:
		cloud.stand_beside(box, beside_height, tip_gap, side_gap, end)
	else:
		cloud.stand_over(box, tip_gap, side_gap, end)


func _steps_of(kind: String) -> Array[Dictionary]:
	match kind:
		CHECK:
			return check_steps
		OPEN:
			return open_steps
	return reply_steps


func _start(steps: Array[Dictionary], from: int) -> void:
	_steps = steps
	_index = -1
	_pace = create_tween()
	_pace.tween_interval(start_sec)
	_pace.tween_callback(func() -> void:
		_go_on(from)
		ev_step.emit())


## Step `index` pops out, the ones before it stay beside it while their time lasts; after the last one
## the lights calm down and then the clouds leave.
func _go_on(index: int) -> void:
	_stop_pace()
	if not _begun:
		_begun = true
		_first_times(_kind, shows_per_game)
	_index = index
	_pace = create_tween()
	if index >= _steps.size():
		_pace.tween_interval(stay_sec)
		_pace.tween_callback(_drop)
		return
	var text := tr(str(_steps[index]["text"]))
	clouds[index].say(text if _wide else text.replace("\n", " "))
	_pace.tween_interval(flare_sec)
	_pace.tween_callback(func() -> void:
		_go_on(index + 1)
		ev_step.emit())


func _drop() -> void:
	_stop_pace()
	if _steps.is_empty():
		return
	_steps = []
	_index = -1
	for cloud in clouds:
		cloud.fade()


func _stop_pace() -> void:
	if _pace != null and _pace.is_valid():
		_pace.kill()
	_pace = null


# ------------------------------------------------------------------ Masha

## Masha's plate is up (or about to slam in).
func is_talking() -> bool:
	return _talking


## `on` = something the player opened lies over the table (a club card): her plates wait for it to go,
## then come in order. The game does not wait for them meanwhile.
func hold(on: bool) -> void:
	if _held == on:
		return
	_held = on
	_next_plate()


## The start of the first game: a move takes `seconds`.
func tell_time(seconds: int) -> void:
	if not _masha_tells(time_plate) or seconds <= 0:
		return
	var picture := time_picture.instantiate() as TurnTimePicture
	picture.setup(seconds)
	var content := time_plate.duplicate() as ComicPlateContent
	content.title = tr(content.title).replace("{time}", Cards.seconds_word(seconds))
	_say(content, {"picture": picture}, plate_delay_sec)


## Four cards of `rank` have burned: the player's own minus, or somebody else's.
func tell_four(rank: int, mine: bool) -> void:
	var content := own_four_plate if mine else their_four_plate
	if not _masha_tells(content):
		return
	var cards: Array = range(4).map(func(suit: int) -> Dictionary: return {"card": rank * 4 + suit})
	_say(content, {"cards": cards, "sum": four_sum})


## A plate in line: it slams in after `delay`, once nothing lies over the table and the one before is gone.
func _say(content: ComicPlateContent, extras: Dictionary, delay: float = 0.0) -> void:
	_plates.append({"content": content, "extras": extras, "delay": delay})
	_next_plate()


func _next_plate() -> void:
	if _held or _talking or _plates.is_empty():
		return
	var next: Dictionary = _plates.pop_front()
	_talking = true
	var pause := create_tween()
	pause.tween_interval(float(next["delay"]))
	pause.tween_callback(func() -> void:
		if _held:
			# A card came up during the pause: back in line, the table goes on.
			_plates.push_front(next)
			_talking = false
			ev_silent.emit()
			return
		plate.open(next["content"], next["extras"]))


func _exit_tree() -> void:
	_forget_plates()


## Plates that never came; their pictures belong to nobody else.
func _forget_plates() -> void:
	for waiting: Dictionary in _plates:
		var picture: Node = (waiting["extras"] as Dictionary).get("picture")
		if is_instance_valid(picture) and picture.get_parent() == null:
			picture.free()
	_plates.clear()


## Every plate comes once, only in the first game.
func _masha_tells(content: ComicPlateContent) -> bool:
	return _done == 0 and not _talking and _first_times(content, 1)


func _first_times(what: Variant, times: int) -> bool:
	_shown[what] = int(_shown.get(what, 0)) + 1
	return _shown[what] <= times
