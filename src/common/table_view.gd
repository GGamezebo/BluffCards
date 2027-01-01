class_name TableView
extends Resource

## The table as the server sent it to this player (plain data, server/ts/src/match.ts `viewFor`).
## Written only by the App/Online/Match context; Search / Room / Table / Result read it.
## Never holds other players' cards: the server does not send them.

## How the server names a room after its host (server/ts/src/rpc.ts).
const HOST_TABLE := "Стол · "

@export var data: Dictionary = {}
var entrance_events: Array = []


func set_view(view: Dictionary) -> void:
	data = view
	emit_changed()


func is_empty() -> bool:
	return data.is_empty()


func kind() -> String:
	return str(data.get("kind", "public"))


## The first mission, a duel against Masha (App/Lesson plays it, not the server).
func is_lesson() -> bool:
	return kind() == "lesson"


## What the lesson adds to the table, {} outside of it: `ask` the player may move now, `cue` Masha's
## phrases over the cloth (`LessonCue.tell`), `ranks` the ranks of its small deck, `pace` how much faster the
## table's shows run.
func lesson_task() -> Dictionary:
	return data.get("lesson", {}) if is_lesson() else {}


func mode() -> String:
	return str(data.get("mode", "quick"))


## A public tournament: six players, the best four of them play the final.
func is_cup() -> bool:
	return kind() == "public" and mode() == "series"


func is_cup_final() -> bool:
	return is_cup() and int(data.get("deal_no", 0)) >= 2


func phase() -> String:
	return str(data.get("phase", "waiting"))


func fee() -> int:
	return int(data.get("fee", 0))


## Seats of the table (public: 4 | 6), 0 when the view has none.
func size() -> int:
	return int(data.get("size", 0))


func me() -> int:
	return int(data.get("me", -1))


## My seat, or the one I left when I only watch (-1 = none): the table is drawn from there and the
## result is about it.
func own_seat() -> int:
	return int(data.get("own", me()))


## Back at a table I have left: a bot plays my seat, I only look.
func is_watching() -> bool:
	return me() < 0 and own_seat() >= 0


## I still play this table: seated and, in a tournament, not eliminated.
func is_in_game() -> bool:
	return me() >= 0 and bool(seat(me()).get("alive", true))


## What leaving costs now, the server's word: "free" | "forfeit" (the prize burns) | "surrender"
## (out of the tournament at once).
func leave_cost() -> String:
	return str(data.get("leave", "free"))


func seats() -> Array:
	return data.get("seats", [])


func seat(index: int) -> Dictionary:
	var list := seats()
	return list[index] if index >= 0 and index < list.size() else {}


func seat_name(index: int) -> String:
	if index == me():
		return TranslationServer.translate("Вы")
	return TranslationServer.translate(str(seat(index).get("name", "?")))


func deal() -> Dictionary:
	var d: Variant = data.get("deal", null)
	return d if d is Dictionary else {}


func deal_phase() -> String:
	return str(deal().get("phase", ""))


## My cards as ints (JSON numbers arrive as floats).
func hand() -> Array[int]:
	var out: Array[int] = []
	for c in data.get("hand", []):
		out.append(int(c))
	return out


func result() -> Dictionary:
	var r: Variant = data.get("result", null)
	return r if r is Dictionary else {}


## «Реванш» of the finished game as this player may know it: {game, state: none | offer | open | started | closed,
## left, voted, seats, missed, match}; {} = this table offers none (older server too).
func rematch() -> Dictionary:
	var r: Variant = data.get("rematch", null)
	return r if r is Dictionary and str(r.get("game", "")) == str(data.get("game", "")) else {}


func is_host() -> bool:
	return bool(seat(me()).get("host", false))


func actor() -> int:
	return int(deal().get("actor", -1))


func is_my_turn() -> bool:
	var p := deal_phase()
	return me() >= 0 and actor() == me() and (p == "open" or p == "reply")


## Ranks collected as fours → seat that holds the minus.
func dead_ranks() -> Dictionary:
	var out := {}
	for entry in deal().get("dead", []):
		out[int(entry["rank"])] = int(entry["seat"])
	return out


func title() -> String:
	return title_of(kind(), mode(), fee())


static func title_of(p_kind: String, p_mode: String, p_fee: int) -> String:
	if p_kind == "lesson":
		return TranslationServer.translate("Учебная раздача")
	if p_fee > 0:
		return TranslationServer.translate("Клуб профессионалов")
	return TranslationServer.translate("Быстрая игра" if p_mode == "quick" else "На вылет")


## The name of a room: the players' own, or the one the server makes of its host («Стол · Ира»).
static func company_title(given: String) -> String:
	if given.begins_with(HOST_TABLE):
		return TranslationServer.translate(HOST_TABLE) + TranslationServer.translate(given.trim_prefix(HOST_TABLE))
	return TranslationServer.translate(given)
