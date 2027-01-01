class_name GameRecord
extends RefCounted

## One of the player's last games as the server keeps it (server/ts/src/games.ts + RPC bc_games):
## wording for the «Игры» window and the finished game as a view for the result screen. No rules here.

const MONTHS: Array[String] = ["янв", "фев", "мар", "апр", "мая", "июн", "июл", "авг", "сен", "окт", "ноя", "дек"]
const DAY_SEC := 86400

var data: Dictionary


func _init(p_data: Dictionary = {}) -> void:
	data = p_data


func match_id() -> String:
	return str(data.get("match", ""))


## "done" | "watch" (left with nothing to do there, still running) | "seated" (the seat waits for
## the player) | "playing" (left early or surrendered: no way back, the result comes later) | "aborted".
func state() -> String:
	return str(data.get("state", "done"))


## The table still plays and lets the player in.
func is_running() -> bool:
	return state() in ["watch", "seated"]


## The row opens nothing: the table is gone, or the player left it early and waits for the result.
func is_locked() -> bool:
	return state() in ["playing", "aborted"]


func place() -> int:
	return int(data.get("place", 0))


func title() -> String:
	return TableView.title_of(str(data.get("kind", "public")), str(data.get("mode", "quick")), int(data.get("fee", 0)))


## «Друзья · 5 игроков · сегодня, 14:20», with the chips won: «4 игрока · вчера, 23:05 · +15».
func subtitle() -> String:
	var parts: PackedStringArray = []
	if str(data.get("kind", "")) == "friends":
		parts.append(TranslationServer.translate("Друзья"))
	parts.append(Cards.players_word(int(data.get("size", 0))))
	parts.append(when_text(int(data.get("started", 0))))
	if int(data.get("coins", 0)) > 0 and not is_unseen():
		parts.append("+%s" % Cards.chips(int(data["coins"])))
	return " · ".join(parts)


## Right side of the row: the place, or what a running game offers. A result nobody has opened yet
## does not tell its place.
func badge() -> String:
	match state():
		"watch":
			return TranslationServer.translate("Смотреть")
		"seated":
			return TranslationServer.translate("Вернуться")
		"playing":
			return TranslationServer.translate("Идёт")
		"aborted":
			return TranslationServer.translate("Прервана")
	return TranslationServer.translate("Итог") if is_unseen() else TranslationServer.translate("%d место") % place()


## The game is over and its owner has not opened the result yet. Records from before the server kept
## this say nothing: they count as opened.
func is_unseen() -> bool:
	return state() == "done" and not bool(data.get("seen", true))


## The finished game in the shape of the server's final view (match.ts `viewFor`), for the same result
## screen. `me` is -1: nobody sits at that table any more, the result is about `own`. What an older
## record does not have stays out of the view, nothing is made up.
func to_view() -> Dictionary:
	var players: Array = data.get("players", [])
	var by_seat := _seats_of(players)
	var seats: Array = []
	seats.resize(players.size())
	var groups := {}
	var standings: Array = []
	var prizes := {}
	var awards := {}
	var own := -1
	for i in players.size():
		var player: Dictionary = players[i]
		var seat: int = by_seat[i] if not by_seat.is_empty() else i
		seats[seat] = {"seat": seat, "name": str(player.get("name", "")), "avatar": int(player.get("avatar", 0)),
			"forfeit": bool(player.get("forfeit", false))}
		if player.get("card") is Dictionary and not by_seat.is_empty() and not str(data.get("id", "")).is_empty():
			var card: Dictionary = player["card"]
			seats[seat]["id"] = "game:%s:%d" % [data["id"], seat]
			for key: String in ["level", "title", "respect"]:
				if card.has(key):
					seats[seat][key] = card[key]
		groups.get_or_add(int(player.get("place", 0)), []).append(seat)
		if int(player.get("minus", -1)) >= 0:
			standings.append({"seat": seat, "minus": int(player["minus"])})
		if player.has("coins"):
			prizes[str(seat)] = int(player["coins"])
		if player.get("awards") is Array:
			awards[str(seat)] = player["awards"]
		if bool(player.get("me", false)):
			own = seat
	var places := groups.keys()
	places.sort()
	var result := {"final": true, "standings": standings, "place": place(), "coins": int(data.get("coins", 0)),
		"placements": places.map(func(p: int) -> Array: return groups[p])}
	if prizes.size() == players.size():
		result["prizes"] = prizes
	if not awards.is_empty():
		result["awards"] = awards
	var extra: Variant = data.get("extra", null)
	if extra is Dictionary:
		if extra.has("personalStats"):
			result["personalStats"] = extra["personalStats"]
		if extra.has("contracts"):
			result["contracts"] = extra["contracts"]
		if extra.has("progress"):
			result["progress"] = extra["progress"]
		# The moment names seats: without them its author and checker would be somebody else.
		if extra.has("moment") and not by_seat.is_empty():
			result["moment"] = extra["moment"]
	return {"game": str(data.get("id", "")), "kind": str(data.get("kind", "public")), "mode": str(data.get("mode", "quick")),
		"fee": int(data.get("fee", 0)), "size": int(data.get("size", players.size())), "phase": "finished",
		"me": -1, "own": own, "leave": "free", "seats": seats, "result": result}


## Seat of every player in list order; [] unless each seat of the table is named exactly once.
static func _seats_of(players: Array) -> Array[int]:
	var out: Array[int] = []
	for player: Dictionary in players:
		var seat := int(player.get("seat", -1))
		if seat < 0 or seat >= players.size() or seat in out:
			return []
		out.append(seat)
	return out


## Local day and time: «сегодня, 14:20», «вчера, 23:05», «12 дек, 09:00». `unix_ms` in UTC.
static func when_text(unix_ms: int) -> String:
	var shift := int(Time.get_time_zone_from_system().get("bias", 0)) * 60
	var at := floori(unix_ms / 1000.0) + shift
	var days_ago := floori((Time.get_unix_time_from_system() + shift) / DAY_SEC) - floori(float(at) / DAY_SEC)
	var d := Time.get_datetime_dict_from_unix_time(at)
	var day := "%d %s" % [int(d["day"]), TranslationServer.translate(MONTHS[int(d["month"]) - 1])]
	if days_ago == 0:
		day = TranslationServer.translate("сегодня")
	elif days_ago == 1:
		day = TranslationServer.translate("вчера")
	return "%s, %02d:%02d" % [day, int(d["hour"]), int(d["minute"])]
