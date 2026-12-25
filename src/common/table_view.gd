class_name TableView
extends Resource

## The table as the server sent it to this player (plain data, server/ts/src/match.ts `viewFor`).
## Written only by the App/Online/Match context; Search / Room / Table / Result read it.
## Never holds other players' cards: the server does not send them.

@export var data: Dictionary = {}
var entrance_events: Array = []


func set_view(view: Dictionary) -> void:
	data = view
	emit_changed()


func is_empty() -> bool:
	return data.is_empty()


func kind() -> String:
	return str(data.get("kind", "public"))


## The second practice after the lesson, «Мой ход»: you open and declare, the next bot checks.
func is_story() -> bool:
	return kind() == "lesson" and bool(data.get("story", false))


func is_practice() -> bool:
	return kind() == "lesson" and str(data.get("variant", "")) == "own"


func is_transfer_lesson() -> bool:
	return kind() == "lesson" and str(data.get("variant", "")) == "transfer"


## The first lesson: the only move is opening a card.
func is_check_lesson() -> bool:
	return kind() == "lesson" and str(data.get("variant", "")) == ""


func story_step() -> String:
	return str(data.get("variant", "")) if is_story() else ""


func story_cards() -> Array[int]:
	var out: Array[int] = []
	if is_story():
		for card in data.get("storyCards", []):
			out.append(int(card))
	return out


func mode() -> String:
	return str(data.get("mode", "quick"))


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
		return "Вы"
	return str(seat(index).get("name", "?"))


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
		return "Учебная раздача"
	if p_fee > 0:
		return "Клуб профессионалов"
	return "Быстрая игра" if p_mode == "quick" else "На вылет"
