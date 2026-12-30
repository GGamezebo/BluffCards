class_name PlayerProfile
extends Resource

## The signed-in player as the server reported it (shared live `.tres`, written only by the
## App/Online context). Screens read it and listen to `changed`.

@export var signed_in: bool = false
@export var user_id: String = ""
@export var display_name: String = "Гость"
## The player chose a name; until then the lobby asks for one (the server gave a random one).
@export var named: bool = false
@export var balance: int = 1000
@export var avatar: int = 1
@export var visited: bool = false
@export_range(0, 2) var completed_games: int = 0
## Finished games whose result the player has not opened yet (the badge on «Игры»).
@export var unseen_games: int = 0
@export var lesson_done: bool = false
@export var respect: int = 0
## Club prestige of all time, for prize places in paid tournaments only; never spent (concept/economy.md).
@export var prestige: int = 0
## Prestige of the running season.
@export var season_prestige: int = 0
## 1..100, counted by the server from experience (the last ten also ask for prestige).
@export var level: int = 1
var club_bonus := 0
## Experience inside the level and what the next one costs (0 at the top).
@export var level_xp: int = 0
@export var level_xp_need: int = 100
## Lifetime prestige the next level asks for, 0 = none.
@export var level_prestige_need: int = 0
var level_rewards: Array[Dictionary] = []
var level_items: Array[Dictionary] = []
## Counted prizes already paid by the server, {level, kind, id, amount}: told of, never part of the inventory.
var level_grants: Array[Dictionary] = []
## Owned rewards nobody has shown to the player yet, `kind:id` (`RewardSet.key_of`); the server keeps the list.
var new_rewards: Array[String] = []

## The title shown to the others: the player's choice ("" = none) or the server default.
var season_envelope: Dictionary = {}
var season_king := false
var title: String = ""
var title_auto: bool = true
## The server lets the player choose (an older one says nothing about titles).
var title_choice: bool = false

const TITLES := {"season_king": "Король сезона", "guest": "Званый гость", "regular": "Завсегдатай", "sharper": "Шулер", "virtuoso": "Виртуоз"}
## "guest" | "Google" | "Apple" | "Telegram"
@export var provider: String = "guest"
## Table the player still sits at (rejoin after a restart), "" = none.
@export var active_match: String = ""
## The server runs with its dev flag and obeys the dev window.
@export var dev_tools: bool = false
## Entry fees of the club of professionals.
var season_pass: Dictionary = {}


func equipped(slot: String) -> String:
	return str(season_pass.get("equipped", {}).get(slot, ""))


var cups: Dictionary = {}
var tournament_rewards: Array[Dictionary] = []
@export var fees: Array[int] = [100, 500, 2500, 10000, 50000]
## Free public tables from the server catalog: {mode, size, prize} (prize = first place, chips).
@export var free_tables: Array[Dictionary] = [
	{"mode": "quick", "size": 4, "prize": 30}, {"mode": "quick", "size": 6, "prize": 40},
	{"mode": "series", "size": 6, "prize": 180},
]
## Seat counts of the paid club from the server catalog: {size, shares} (bank shares by place, percent).
@export var paid_tables: Array[Dictionary] = [
	{"size": 6, "shares": [50, 30, 20]},
]


func apply(data: Dictionary) -> void:
	if str(data.get("user_id", user_id)) != user_id:
		level_items.clear()
		level_grants.clear()
		new_rewards.clear()
	club_bonus = int(data.get("club_bonus", 0))
	level_rewards = _dicts(data.get("level_rewards"), [])
	if data.get("level_items") is Array:
		level_items = _dicts(data["level_items"], [])
	level_grants = _dicts(data.get("level_grants"), [])
	if data.get("new_rewards") is Array:
		new_rewards.assign(data["new_rewards"].map(func(key: Variant) -> String: return str(key)))
	season_envelope = data.season_envelope.duplicate(true) if data.get("season_envelope") is Dictionary else {}
	season_king = bool(data.get("season_king", false))
	title_choice = data.has("title")
	title_auto = not title_choice or bool(data.get("title_auto", true))
	title = str(data.get("title", ""))
	signed_in = true
	user_id = str(data.get("user_id", user_id))
	display_name = str(data.get("name", display_name))
	named = bool(data.get("named", named))
	balance = int(data.get("balance", balance))
	avatar = int(data.get("avatar", avatar))
	visited = bool(data.get("visited", visited))
	completed_games = clampi(int(data.get("completed_games", completed_games)), 0, 2)
	unseen_games = int(data.get("unseen_games", unseen_games))
	lesson_done = bool(data.get("lesson_done", lesson_done))
	respect = int(data.get("respect", respect))
	prestige = int(data.get("prestige", prestige))
	season_prestige = int(data.get("season_prestige", season_prestige))
	level = int(data.get("level", level))
	level_xp = int(data.get("level_xp", level_xp))
	level_xp_need = int(data.get("level_xp_need", level_xp_need))
	level_prestige_need = int(data.get("level_prestige_need", level_prestige_need))
	provider = str(data.get("provider", provider))
	dev_tools = data.get("dev", false) == true
	active_match = str(data.get("active_match", ""))
	var fee_list: Variant = data.get("fees", null)
	if fee_list is Array:
		var parsed: Array[int] = []
		for f in fee_list:
			parsed.append(int(f))
		fees = parsed
	season_pass = data.get("pass", {})
	cups = data.get("cups", {})
	tournament_rewards = _dicts(data.get("tournament_rewards"), tournament_rewards)
	free_tables = _dicts(data.get("free_tables", null), free_tables)
	paid_tables = _dicts(data.get("paid_tables", null), paid_tables)
	emit_changed()


## First prize of a free table, 0 when the catalog has no such table.
func free_prize(mode: String, size: int) -> int:
	for table in free_tables:
		if str(table.get("mode", "")) == mode and int(table.get("size", 0)) == size:
			return int(table.get("prize", 0))
	return 0


## Seat counts of the paid club, in catalog order.
func paid_sizes() -> Array[int]:
	var out: Array[int] = []
	for table in paid_tables:
		out.append(int(table.get("size", 0)))
	return out


## Seats to play this format again: an old game may name a table the catalog has no more.
func offered_size(mode: String, size: int, fee: int) -> int:
	var sizes := paid_sizes()
	if fee <= 0:
		sizes.clear()
		for table in free_tables:
			if str(table.get("mode", "")) == mode:
				sizes.append(int(table.get("size", 0)))
	return size if size in sizes or sizes.is_empty() else sizes[0]


## Bank shares (percent, by place) of a paid table with this many seats; [] when unknown.
func paid_shares(size: int) -> Array:
	for table in paid_tables:
		if int(table.get("size", 0)) == size:
			return table.get("shares", []) as Array
	return []


static func _dicts(value: Variant, fallback: Array[Dictionary]) -> Array[Dictionary]:
	if not value is Array:
		return fallback
	var out: Array[Dictionary] = []
	for entry in value:
		if entry is Dictionary:
			out.append(entry)
	return out if not out.is_empty() else fallback


## The reward `kind:id` is in the player's inventory (never guessed from the level).
func owns(key: String) -> bool:
	if signed_in and key in season_pass.get("owned", []):
		return true
	return signed_in and level_items.any(func(item: Dictionary) -> bool: return "%s:%s" % [item.get("kind", ""), item.get("id", "")] == key)


## Words of a title, "" for none and for one this version does not know.
static func title_name(id: String) -> String:
	return TranslationServer.translate(TITLES[id]) if TITLES.has(id) else ""


## Ids of the owned titles this version knows, the eldest first.
func owned_titles() -> Array[String]:
	var items := level_items.filter(func(item: Dictionary) -> bool:
		return item.get("kind") == "title" and TITLES.has(str(item.get("id", ""))) and int(item.get("level", 0)) > 0)
	items.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return int(a["level"]) > int(b["level"]))
	var out: Array[String] = []
	if season_king:
		out.append("season_king")
	for item in items:
		out.append(str(item["id"]))
	return out


## Id of the title the others see now, "" = none.
func shown_title() -> String:
	if title_choice or not title_auto:
		return title
	var owned := owned_titles()
	return owned[0] if not owned.is_empty() else ""


func club_title() -> String:
	return title_name(shown_title())


func provider_title() -> String:
	return "Гость" if provider == "guest" else provider
