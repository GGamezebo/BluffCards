class_name GameRecord
extends RefCounted

## One of the player's last games as the server keeps it (server/ts/src/games.ts + RPC bc_games):
## wording for the «Игры» window and for the message about a finished game. No rules here.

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
		parts.append("Друзья")
	parts.append(Cards.players_word(int(data.get("size", 0))))
	parts.append(when_text(int(data.get("started", 0))))
	if int(data.get("coins", 0)) > 0:
		parts.append("+%s" % Cards.chips(int(data["coins"])))
	return " · ".join(parts)


## Right side of the row: the place, or what a running game offers.
func badge() -> String:
	match state():
		"watch":
			return "Смотреть"
		"seated":
			return "Вернуться"
		"playing":
			return "Идёт"
		"aborted":
			return "Прервана"
	return "%d место" % place()


## «2 место · +15 фишек», «4 место · вы сдались».
func outcome() -> String:
	var parts: PackedStringArray = ["%d место" % place()]
	if bool(data.get("forfeit", false)):
		parts.append("вы сдались" if str(data.get("mode", "")) == "series" else "за вас доиграл бот")
	elif int(data.get("coins", 0)) > 0:
		parts.append("+%s фишек" % Cards.chips(int(data["coins"])))
	return " · ".join(parts)


## Local day and time: «сегодня, 14:20», «вчера, 23:05», «12 дек, 09:00». `unix_ms` in UTC.
static func when_text(unix_ms: int) -> String:
	var shift := int(Time.get_time_zone_from_system().get("bias", 0)) * 60
	var at := floori(unix_ms / 1000.0) + shift
	var days_ago := floori((Time.get_unix_time_from_system() + shift) / DAY_SEC) - floori(float(at) / DAY_SEC)
	var d := Time.get_datetime_dict_from_unix_time(at)
	var day := "%d %s" % [int(d["day"]), MONTHS[int(d["month"]) - 1]]
	if days_ago == 0:
		day = "сегодня"
	elif days_ago == 1:
		day = "вчера"
	return "%s, %02d:%02d" % [day, int(d["hour"]), int(d["minute"])]
