extends IScene

## App/Online context: the connection to the server for the whole session.
## Signs in as a guest (device id), keeps the profile and the socket (reconnects by itself),
## answers OnlineEvents requests with RPCs and opens App/Online/Match (`ev.join_match`) for a table.
## The table itself lives in the nested Match context; nobody else touches Nakama.

@export var online_events: OnlineEvents
@export var online_config: OnlineConfig
@export var online_link: OnlineLink
@export var profile: PlayerProfile
@export var gift: ClubGift
@export var contracts: DailyContracts
@export var notices: Notices
@export var log_settings: LogSettings
## The addon's Nakama.gd node (no autoload).
@export var nakama_node: Node
## Opened results the server has not heard of yet, by account, on the device.
@export var seen_path: String = "user://seen_games.cfg"

@export_group("Contracts")
## The new day is asked for this long after the old one ends, seconds: not every client at one moment.
@export var day_jitter_sec: Vector2 = Vector2(1.0, 6.0)
## A failed answer is asked for again after this long.
@export var contracts_retry_sec: float = 20.0
## Coming back to the app asks again, but not more often than this.
@export var resume_gap_sec: float = 15.0

const SEEN_SECTION := "unsent"
const REWARDS_SECTION := "rewards"
## Socket notification codes (server/ts/src/rpc.ts).
const NOTE_ROOM_INVITE := 100
const NOTE_GAME_RESULT := 101
const NOTE_COMPANY := 102

var _listener := EventListener.new()
var _log: LogChannel
var _client := OnlineClient.new()
## The finished first mission is not on the server yet.
var _lesson_unsent: bool = false
## Account the lobby data belongs to; "" until the first profile.
var _account: String = ""
## Grows with every change of account: an answer asked for before it is dropped.
var _epoch: int = 0
var _social_request := 0
var _followed := {}
var _creating_room := false
## Number of the last request; the `_*_at` below hold numbers of requests to tell old answers from new.
var _request: int = 0
var _profile_at: int = 0
var _games_at: int = 0
var _unseen_at: int = 0
var _balance_at: int = 0
## The last start or end of a title on its way: a profile asked for before it may still have the old one.
var _title_at: int = 0
## The same for the picture of the player.
var _avatar_at: int = 0
## Friend requests without an answer yet: a second tap sends nothing.
var _adding: Dictionary[String, bool] = {}
## When the contracts were last asked for, `Time.get_ticks_msec()`.
var _contracts_asked: int = 0
var _claiming: bool = false
var _late_notices: Dictionary = {}
var _day_timer: Timer
## The last start or end of a seen mark on its way: a count asked for before it is out of date.
var _marks_at: int = 0
## Opened results the server has not heard of yet (game ids), kept on the device.
var _seen_unsent: Array[String] = []
## Every result opened for this account, told to the server or not.
var _seen: Dictionary[String, bool] = {}
## Waiting results of the last list: opening one of them takes it off the badge at once.
var _listed_unseen: Array[String] = []
var _seen_sending: bool = false
## Rewards shown to the player and not confirmed to the server yet, kept on the device beside the results.
var _rewards_unsent: Array[String] = []
const REWARD_KEYS_MAX := 200 # server/ts/src/config.ts
## Every reward shown to this account since the start: an answer from before the confirmation brings none back.
var _rewards_shown: Dictionary[String, bool] = {}
var _rewards_sending: bool = false
## A count was dropped as out of date: ask again when the marks are through.
var _recount: bool = false
## A table search waits for its answer.
var _finding: bool = false
var _find_request := 0
var _connecting: bool = false
var _retry_timer: Timer
var _gift_timer: Timer
var _gift_busy := false
var _closing: bool = false


func initialize(_data: Dictionary) -> void:
	_log = LogChannel.new("online", log_settings)
	online_config.load_overrides()
	_client.setup(nakama_node, online_config)
	online_link.client = _client
	_retry_timer = Timer.new()
	_retry_timer.one_shot = true
	_retry_timer.timeout.connect(_connect)
	add_child(_retry_timer)
	_day_timer = Timer.new()
	_day_timer.one_shot = true
	_day_timer.timeout.connect(_load_contracts)
	add_child(_day_timer)
	contracts.reset()
	_gift_timer = Timer.new()
	_gift_timer.one_shot = true
	_gift_timer.timeout.connect(_load_gift)
	add_child(_gift_timer)
	gift.clear()
	_listener.add(online_events.ev_load_club_gift, _load_gift)
	_listener.add(online_events.ev_claim_club_gift, _claim_gift)
	_listener.add(online_events.ev_load_contracts, _load_contracts)
	_listener.add(online_events.ev_claim_contracts, _on_claim_contracts)
	_listener.add(online_events.ev_find_table, _on_find_table)
	_listener.add(online_events.ev_open_rematch, _on_open_rematch)
	_listener.add(online_events.ev_create_room, _on_create_room)
	_listener.add(online_events.ev_join_room, _on_join_room)
	_listener.add(online_events.ev_open_company, _on_open_company)
	_listener.add(online_events.ev_gather_company, _on_open_company)
	_listener.add(online_events.ev_lesson_done, _on_lesson_done)
	_listener.add(online_events.ev_refresh_profile, _refresh_profile)
	_listener.add(online_events.ev_mark_visited, _on_mark_visited)
	_listener.add(online_events.ev_season_seen, _on_season_seen)
	_listener.add(online_events.ev_load_leaders, _on_load_leaders)
	_listener.add(online_events.ev_load_social, _on_load_social)
	_listener.add(online_events.ev_load_games, _on_load_games)
	_listener.add(online_events.ev_open_game, _on_open_game)
	_listener.add(online_events.ev_game_seen, _on_game_seen)
	_listener.add(online_events.ev_add_friend, _on_add_friend)
	_listener.add(online_events.ev_load_relation, _on_load_relation)
	_listener.add(online_events.ev_equip, _on_equip)
	_listener.add(online_events.ev_set_title, _on_set_title)
	_listener.add(online_events.ev_set_avatar, _on_set_avatar)
	_listener.add(online_events.ev_apply_reward_title, _on_set_title)
	_listener.add(online_events.ev_rewards_seen, _on_rewards_seen)
	_listener.add(online_events.ev_create_company, _on_create_company)
	_listener.add(online_events.ev_edit_company, _on_edit_company)
	_listener.add(online_events.ev_invite, _on_invite)
	_listener.add(online_events.ev_report, _on_report)
	_listener.add(online_events.ev_load_blocked, _on_load_blocked)
	_listener.add(online_events.ev_unblock, _on_unblock)
	_listener.add(online_events.ev_set_name, _on_set_name)
	_listener.add(online_events.ev_suggest_name, _on_suggest_name)
	_listener.add(online_events.ev_link_account, _on_link_account)
	_listener.add(online_events.ev_delete_account, _on_delete_account)
	_log.info("ready", {"server": online_config.address()})
	_connect()


func deinit() -> void:
	_closing = true
	_epoch += 1
	_listener.deinit()
	if online_link.socket != null:
		online_link.socket.close()
	online_link.set_socket(null)
	online_link.client = null
	super.deinit()


# ------------------------------------------------------------- connection

func _connect() -> void:
	if _connecting or _closing:
		return
	_connecting = true
	online_events.ev_status.emit("Подключение…")
	if not await _client.sign_in_async():
		_fail_connect("sign_in")
		return
	var socket := _client.create_socket()
	var result: NakamaAsyncResult = await socket.connect_async(_client.session, true, online_config.socket_timeout_sec)
	if _closing:
		return
	if result.is_exception():
		_fail_connect("socket")
		return
	socket.closed.connect(_on_socket_closed.bind(socket))
	socket.received_notification.connect(_on_notification)
	socket.received_status_presence.connect(_friend_presence.bind(socket))
	_connecting = false
	online_link.set_socket(socket)
	online_events.ev_status.emit("")
	online_events.ev_social_changed.emit()
	_log.info("connected", {"server": online_config.address()})
	await _refresh_profile()
	var active := profile.active_match
	if not active.is_empty():
		profile.active_match = ""
		_log.info("rejoin_active", {"match": active})
		_open_match({"match_id": active})


func _fail_connect(stage: String) -> void:
	_connecting = false
	_log.warn("connect_failed", {"stage": stage, "error": _client.last_error, "server": online_config.address()})
	online_events.ev_status.emit("Нет связи с сервером · повторяем…")
	if not _closing:
		_retry_timer.start(online_config.retry_sec)


func _on_socket_closed(socket: NakamaSocket) -> void:
	if online_link.socket != socket or _closing:
		return
	_log.warn("socket_closed")
	_social_request += 1
	_followed.clear()
	online_events.ev_friend_presence.emit("", false)
	online_link.set_socket(null)
	online_events.ev_status.emit("Связь потеряна · переподключаемся…")
	_retry_timer.start(online_config.retry_sec)


func _online_or_toast() -> bool:
	if online_link.is_online():
		return true
	online_events.ev_toast.emit("Нет связи с сервером")
	return false


func _refresh_profile() -> void:
	var epoch := _epoch
	var request := _next_request()
	var data := await _client.rpc_async("bc_profile")
	if epoch != _epoch:
		return
	if data.has("error"):
		_log.warn("profile_failed", {"error": data["error"]})
		return
	if request < _profile_at:
		return
	_profile_at = request
	_use_account(str(data.get("user_id", "")))
	if data.has("unseen_games"):
		_apply_unseen(request, int(data["unseen_games"]) - _seen_unsent.size())
		data.erase("unseen_games")
	if request < _balance_at:
		data["balance"] = profile.balance
	if request < _title_at and data.has("title"):
		data.merge({"title": profile.title, "title_auto": profile.title_auto}, true)
	if request < _avatar_at:
		data["avatar"] = profile.avatar
	if data.get("new_rewards") is Array:
		data["new_rewards"] = data["new_rewards"].filter(func(key: Variant) -> bool: return not _rewards_shown.has(str(key)))
	profile.apply(data)
	_load_contracts()
	_load_gift()
	if _lesson_unsent:
		_on_lesson_done()
	_send_seen()
	_send_rewards()
	_log.info("profile", {"balance": profile.balance, "provider": profile.provider})


func _next_request() -> int:
	_request += 1
	return _request


## The profile names the account: its unsent marks come from the device.
func _use_account(user_id: String) -> void:
	if user_id.is_empty() or user_id == _account:
		return
	if not _account.is_empty():
		_log.info("account_changed")
		_forget_session()
	_account = user_id
	var config := ConfigFile.new()
	config.load(seen_path)
	for id: String in config.get_value(SEEN_SECTION, _account, PackedStringArray()):
		if not id in _seen_unsent:
			_seen_unsent.append(id)
		_seen[id] = true
	_save_unsent()
	for key: String in config.get_value(REWARDS_SECTION, _account, PackedStringArray()):
		if not key in _rewards_unsent:
			_rewards_unsent.append(key)
		_rewards_shown[key] = true


## Nothing of the previous account stays in memory or on screen, its late answers are dropped.
func _forget_session() -> void:
	_epoch += 1
	_account = ""
	_follow_friends([])
	_lesson_unsent = false
	_seen_unsent.clear()
	_seen.clear()
	_listed_unseen.clear()
	_seen_sending = false
	_rewards_unsent.clear()
	_rewards_shown.clear()
	_rewards_sending = false
	_recount = false
	profile.unseen_games = 0
	profile.active_match = ""
	if _day_timer != null:
		_day_timer.stop()
	contracts.reset()
	if gift != null:
		gift.clear()
	_gift_busy = false
	if _gift_timer != null:
		_gift_timer.stop()
	_late_notices.clear()
	notices.clear()
	if _claiming:
		_claiming = false
		online_events.ev_contracts_failed.emit()
	online_events.ev_games.emit([])
	online_events.ev_social.emit({})
	if _finding:
		_finding = false
		online_events.ev_find_failed.emit()


func _save_unsent() -> void:
	_save_marks(SEEN_SECTION, _seen_unsent)


func _save_marks(section: String, marks: Array[String]) -> void:
	if _account.is_empty():
		return
	var config := ConfigFile.new()
	config.load(seen_path) # other accounts of this device stay
	if not marks.is_empty():
		config.set_value(section, _account, PackedStringArray(marks))
	elif config.has_section_key(section, _account):
		config.erase_section_key(section, _account)
	else:
		return
	var error := config.save(seen_path)
	if error != OK:
		_log.warn("seen_save_failed", {"error": error})


func _on_notification(note: NakamaAPI.ApiNotification) -> void:
	# Nakama system notifications for a friend request or acceptance.
	if note.code in [-2, -3, NOTE_COMPANY]:
		online_events.ev_social_changed.emit()
		return
	var content: Variant = JSON.parse_string(note.content)
	if not content is Dictionary:
		return
	match note.code:
		NOTE_ROOM_INVITE:
			online_events.ev_invite_received.emit(str(content.get("code", "")), str(content.get("from", "Друг")))
		NOTE_GAME_RESULT:
			_on_game_result(GameRecord.new(content))


## A game the player had left is over. No message: the badge on «Игры» says that a result waits, and a
## player at another table is not disturbed.
func _on_game_result(record: GameRecord) -> void:
	_log.info("game_result", {"place": record.place(), "coins": record.data.get("coins", 0)})
	online_events.ev_game_finished.emit()
	_refresh_profile()


## Close the current table (if any) and open App/Online/Match for this one.
func _open_match(data: Dictionary) -> void:
	add_event("ev.close_match")
	add_event("ev.join_match", data)


# ------------------------------------------------------------- tables

func _on_find_table(mode: String, size: int, fee: int) -> void:
	if _finding:
		return
	if not _online_or_toast():
		online_events.ev_find_failed.emit()
		return
	_log.info("find_table", {"mode": mode, "size": size, "fee": fee})
	_finding = true
	_find_request += 1
	var request := _find_request
	var epoch := _epoch
	var data := await _client.rpc_async("bc_find_table", {"mode": mode, "size": size, "fee": fee})
	if epoch != _epoch or request != _find_request:
		return
	_finding = false
	if data.has("error"):
		online_events.ev_toast.emit(MatchOps.error_text(str(data["error"])) if data["error"] == "not_enough_chips" else "Не удалось найти стол")
		online_events.ev_find_failed.emit()
		return
	if data.get("active", false):
		_open_match({"match_id": str(data["match_id"])})
		return
	_open_match({"match_id": str(data["match_id"]), "mode": mode, "size": size, "fee": fee})


func _on_create_room(invite_ids: Array) -> void:
	if _creating_room or not _online_or_toast():
		return
	if invite_ids.size() > FriendsWindow.MAX_GUESTS:
		online_events.ev_toast.emit(tr("Выберите до %d друзей") % FriendsWindow.MAX_GUESTS)
		return
	_creating_room = true
	var epoch := _epoch
	var data := await _client.rpc_async("bc_create_room", {"size": 6 if invite_ids.size() >= 4 else 4})
	_creating_room = false
	if epoch != _epoch:
		return
	if data.has("error"):
		online_events.ev_toast.emit("Не удалось создать комнату")
		return
	_log.info("room_created", {"code": data.get("code", ""), "invites": invite_ids.size()})
	_open_match({"match_id": str(data["match_id"])})
	if not invite_ids.is_empty():
		_on_invite(str(data["code"]), invite_ids, "")


func _on_join_room(code: String) -> void:
	if not _online_or_toast():
		return
	var data := await _client.rpc_async("bc_join_room", {"code": code.strip_edges().to_upper()})
	if data.has("error"):
		online_events.ev_toast.emit(tr("Комната %s не найдена") % code.to_upper() if data["error"] == "room_not_found" else tr("Нужно шесть букв или цифр"))
		return
	_open_match({"match_id": str(data["match_id"])})


func _on_open_company(company_id: String, invite_ids: Array = []) -> void:
	if invite_ids.size() > FriendsWindow.MAX_GUESTS:
		online_events.ev_toast.emit("За столом максимум 6 человек")
		return
	if _creating_room or not _online_or_toast():
		return
	_creating_room = true
	var epoch := _epoch
	var data := await _client.rpc_async("bc_open_company", {"company_id": company_id})
	_creating_room = false
	if epoch != _epoch:
		return
	if data.has("error"):
		online_events.ev_toast.emit("Компания не найдена")
		return
	_open_match({"match_id": str(data["match_id"])})
	if not invite_ids.is_empty():
		_on_invite(str(data["code"]), invite_ids, "")


func _on_open_game(match_id: String) -> void:
	if not _online_or_toast():
		return
	_log.info("open_game", {"match": match_id})
	_open_match({"match_id": match_id})


## The new table of a rematch, over the result that asked for it.
func _on_open_rematch(match_id: String) -> void:
	_find_request += 1
	_finding = false
	_log.info("open_rematch", {"match": match_id})
	_open_match({"match_id": match_id, "rematch": true})


# ------------------------------------------------------------- lobby data

func _on_mark_visited() -> void:
	if profile.visited:
		return
	profile.visited = true
	await _client.rpc_async("bc_mark_visited")


## The mission needs no server, so it may end offline: the news waits for the next connection.
func _on_lesson_done() -> void:
	_lesson_unsent = false
	if profile.lesson_done:
		return
	profile.lesson_done = true
	profile.visited = true
	var epoch := _epoch
	var data := await _client.rpc_async("bc_lesson_done")
	if epoch == _epoch and data.has("error"):
		_lesson_unsent = true
		_log.warn("lesson_done_unsent", {"error": data["error"]})


func _on_season_seen(owner: String, season: int) -> void:
	if owner != profile.user_id or not profile.signed_in:
		return
	var epoch := _epoch
	var data := await _client.rpc_async("bc_season_seen", {"season": season})
	if epoch == _epoch and data.has("error"):
		_log.warn("season_seen_failed", {"season": season})


func _on_load_leaders(board: String, scope: String) -> void:
	var epoch := _epoch
	var data := await _client.rpc_async("bc_leaders", {"board": board, "scope": scope})
	if epoch != _epoch:
		return
	if data.has("error"):
		_log.warn("leaders_failed", {"board": board, "scope": scope, "error": data["error"]})
	data.merge({"board": board, "scope": scope})
	online_events.ev_leaders.emit(data)


func _on_load_social() -> void:
	var epoch := _epoch
	_social_request += 1
	var request := _social_request
	var data := await _client.rpc_async("bc_social")
	if epoch == _epoch and request == _social_request and data.get("friends") is Array:
		online_events.ev_social.emit(data)
		_follow_friends(data["friends"], data.get("companies", []))


## Company members share presence without becoming personal friends.
func _follow_friends(friends: Array, companies: Array = []) -> void:
	var socket := online_link.socket
	if socket == null:
		_followed.clear()
		return
	var added := PackedStringArray()
	var removed := PackedStringArray()
	var confirmed := {}
	for f: Dictionary in friends:
		if int(f.get("state", 0)) != 0:
			continue
		var id := str(f["id"])
		confirmed[id] = true
	for company: Dictionary in companies:
		for member: String in company.get("members", []):
			confirmed[member] = true
	for id: String in confirmed:
		if not _followed.has(id):
			_followed[id] = {}
			added.append(id)
	for id: String in _followed.keys():
		if not confirmed.has(id):
			_followed.erase(id)
			removed.append(id)
	if not removed.is_empty():
		socket.unfollow_users_async(removed)
	if added.is_empty():
		return
	var snapshot := await socket.follow_users_async(added, PackedStringArray())
	if socket != online_link.socket:
		return
	# Nakama omits an empty presences array. The SDK may reject that initial
	# snapshot even though subsequent presence events are already subscribed.
	if snapshot == null or snapshot.is_exception():
		_log.debug("presence_snapshot_missing", {"count": added.size()})
		return
	for presence in snapshot.presences:
		if _followed.has(presence.user_id):
			_followed[presence.user_id][presence.session_id] = true
	for id in added:
		if _followed.has(id):
			online_events.ev_friend_presence.emit(id, not _followed[id].is_empty())


func _friend_presence(event: NakamaRTAPI.StatusPresenceEvent, socket: NakamaSocket) -> void:
	if socket != online_link.socket:
		return
	var changed := {}
	for presence in event.leaves:
		if _followed.has(presence.user_id):
			_followed[presence.user_id].erase(presence.session_id)
			changed[presence.user_id] = true
	for presence in event.joins:
		if _followed.has(presence.user_id):
			_followed[presence.user_id][presence.session_id] = true
			changed[presence.user_id] = true
	for id: String in changed:
		online_events.ev_friend_presence.emit(id, not _followed[id].is_empty())


func _on_load_games() -> void:
	var epoch := _epoch
	var request := _next_request()
	var data := await _client.rpc_async("bc_games")
	if epoch != _epoch:
		return
	if data.has("error"):
		_log.warn("games_failed", {"error": data["error"]})
		return
	if request < _games_at:
		return
	_games_at = request
	var games: Variant = data.get("games", [])
	if not games is Array:
		games = []
	_listed_unseen.clear()
	var pending_before := _seen_unsent.size()
	for game: Dictionary in games:
		var id := str(game.get("id", ""))
		# The server may have saved a mark even if its reply was lost.
		if id in _seen_unsent and game.get("seen", false) and game.get("state", "") == "done":
			_seen_unsent.erase(id)
		if _seen.has(id):
			game["seen"] = true
		if GameRecord.new(game).is_unseen():
			_listed_unseen.append(id)
	if pending_before != _seen_unsent.size():
		_save_unsent()
	online_events.ev_games.emit(games)
	# Unlike an aggregate profile count, this list already excludes every local mark.
	if request > _unseen_at:
		_unseen_at = request
		profile.unseen_games = _listed_unseen.size()
	profile.emit_changed()
	_send_seen()


## The number on the badge from an answer to `request`. A count that crossed a seen mark on its way may
## be from before it: dropped and asked for again.
func _apply_unseen(request: int, count: int) -> void:
	if _seen_sending or request < _marks_at:
		_recount = true
	elif request > _unseen_at:
		_unseen_at = request
		profile.unseen_games = maxi(0, count)


## The badge and the list know at once, the server as soon as it can be reached.
func _on_game_seen(game_id: String) -> void:
	if game_id.is_empty() or _seen.has(game_id):
		return
	_seen[game_id] = true
	_seen_unsent.append(game_id)
	_save_unsent()
	if game_id in _listed_unseen:
		_listed_unseen.erase(game_id)
		profile.unseen_games = maxi(0, profile.unseen_games - 1)
		profile.emit_changed()
	_send_seen()


## One mark at a time. A failed one stays for the next refresh of the profile or the list.
func _send_seen() -> void:
	if _seen_sending:
		return
	_seen_sending = true
	var epoch := _epoch
	while not _seen_unsent.is_empty():
		var id := _seen_unsent[0]
		_marks_at = _next_request()
		var data := await _client.rpc_async("bc_game_seen", {"id": id})
		if epoch != _epoch:
			return
		_marks_at = _next_request()
		if id not in _seen_unsent:
			continue # A newer list already confirmed this mark.
		if data.has("error"):
			_seen_sending = false
			_log.warn("game_seen_unsent", {"error": data["error"], "waiting": _seen_unsent.size()})
			return
		_unseen_at = _marks_at
		_seen_unsent.erase(id)
		_save_unsent()
		_log.info("game_seen", {"game": id, "unseen": data.get("unseen", 0)})
		profile.unseen_games = maxi(0, int(data.get("unseen", 0)) - _seen_unsent.size())
		profile.emit_changed()
	_seen_sending = false
	if _recount:
		_recount = false
		_refresh_profile()


## The player has seen them: gone from the profile at once, the server hears of it as soon as it can.
func _on_rewards_seen(keys: Array[String]) -> void:
	for key in keys:
		_rewards_shown[key] = true
		if not key in _rewards_unsent:
			_rewards_unsent.append(key)
	_save_marks(REWARDS_SECTION, _rewards_unsent)
	profile.new_rewards.assign(profile.new_rewards.filter(func(key: String) -> bool: return not _rewards_shown.has(key)))
	profile.emit_changed()
	_send_rewards()


## A failed confirmation stays on the device for the next refresh of the profile; a repeat harms nobody.
func _send_rewards() -> void:
	if _rewards_sending:
		return
	_rewards_sending = true
	var epoch := _epoch
	while not _rewards_unsent.is_empty():
		var keys := _rewards_unsent.slice(0, REWARD_KEYS_MAX)
		var data := await _client.rpc_async("bc_rewards_seen", {"keys": keys})
		if epoch != _epoch:
			return
		if data.has("error"):
			_log.warn("rewards_seen_unsent", {"error": data["error"], "waiting": keys.size()})
			break
		_rewards_unsent.assign(_rewards_unsent.filter(func(key: String) -> bool: return not key in keys))
		_save_marks(REWARDS_SECTION, _rewards_unsent)
		_log.info("rewards_seen", {"count": keys.size()})
	_rewards_sending = false


# ------------------------------------------------------------- «Контракты дня»

## The day may have changed while the app slept, and its clock may have stood still.
func _notification(what: int) -> void:
	if what != NOTIFICATION_APPLICATION_RESUMED and what != NOTIFICATION_APPLICATION_FOCUS_IN:
		return
	if online_link != null and online_link.is_online() and Time.get_ticks_msec() - _contracts_asked >= resume_gap_sec * 1000.0:
		_load_contracts()
		_load_gift()


func _load_gift() -> void:
	if gift == null or _closing or _gift_busy or _account.is_empty():
		return
	if not online_link.is_online():
		_retry_gift()
		return
	_gift_busy = true
	var epoch := _epoch
	var request := _next_request()
	gift.set_state(ClubGift.State.LOADING)
	var data := await _client.rpc_async("bc_club_gift")
	if epoch != _epoch or _closing:
		return
	_gift_busy = false
	_take_gift(request, data)


func _retry_gift() -> void:
	gift.set_state(ClubGift.State.RETRY)
	if _gift_timer != null:
		_gift_timer.start(contracts_retry_sec)


func _take_gift(request: int, data: Dictionary) -> bool:
	if data.get("error") == "off" or (data.has("error") and _client.last_error.to_lower().contains("not found")):
		gift.clear(true)
		if _gift_timer != null:
			_gift_timer.stop()
		return false
	if data.has("error") or not gift.apply_snapshot(data):
		_retry_gift()
		return false
	_take_balance(request, data)
	if _gift_timer != null:
		_gift_timer.start(maxf(0.1, (gift.due_msec - Time.get_ticks_msec()) / 1000.0))
	return true


func _claim_gift(day: String, schedule: String, total: int, token: RefCounted) -> void:
	if _closing or _gift_busy or gift.state != ClubGift.State.READY:
		return
	if day != gift.day or schedule != gift.schedule_id or total != gift.total or Time.get_ticks_msec() >= gift.due_msec:
		_load_gift()
		return
	if not online_link.is_online():
		_retry_gift()
		return
	_gift_busy = true
	var epoch := _epoch
	var request := _next_request()
	gift.set_state(ClubGift.State.CLAIMING)
	var data := await _client.rpc_async("bc_club_gift_claim", {"day": day, "scheduleId": schedule, "expectedTotal": total})
	if epoch != _epoch or _closing:
		return
	var credited := int(data.get("credited", 0))
	var reconcile := data.has("error")
	if reconcile and data.error != "off":
		gift.set_state(ClubGift.State.RECONCILING)
		credited = 0
		request = _next_request()
		data = await _client.rpc_async("bc_club_gift")
		if epoch != _epoch or _closing:
			return
	_gift_busy = false
	if _take_gift(request, data) and gift.day == day:
		if gift.claimed:
			online_events.ev_club_gift_result.emit(token, credited)
		elif reconcile and gift.schedule_id == schedule and gift.total == total:
			_retry_gift()
	if request < maxi(_profile_at, _balance_at):
		_refresh_profile()


func _load_contracts() -> void:
	if not online_link.is_online():
		return # A new connection refreshes the profile and asks by itself.
	_contracts_asked = Time.get_ticks_msec()
	var epoch := _epoch
	var request := _next_request()
	var data := await _client.rpc_async("bc_contracts")
	if epoch == _epoch and not _closing:
		_take_contracts(request, data)


## False = the server gave no contracts.
func _take_contracts(request: int, data: Dictionary) -> bool:
	if data.has("error"):
		# An older server does not know the RPC at all.
		if data["error"] == "off" or _client.last_error.to_lower().contains("not found"):
			contracts.reset(DailyContracts.State.OFF)
		else:
			_log.warn("contracts_failed", {"error": data["error"]})
			_ask_contracts_in(contracts_retry_sec)
		return false
	if contracts.apply(data):
		_take_balance(request, data)
		_ask_contracts_in(contracts.seconds_left() + randf_range(day_jitter_sec.x, day_jitter_sec.y))
		_log.info("contracts", {"day": contracts.day, "rev": contracts.rev, "done": contracts.done().count(true), "chest": contracts.chest})
	var late := int(data.get("late", 0))
	# Several previous days can settle in separate responses today.
	var notice := "%s/%d/%d" % [data.get("day", ""), int(data.get("now", 0)), late]
	if late > 0 and not _late_notices.has(notice):
		_late_notices[notice] = true
		notices.push(tr("Награда за прошлые дни · +%d") % late, "contracts")
	return true


func _ask_contracts_in(sec: float) -> void:
	if _day_timer != null:
		_day_timer.start(sec)


func _take_balance(request: int, data: Dictionary) -> void:
	if not data.has("balance") or request < _balance_at or request < _profile_at:
		return
	_balance_at = request
	if profile.balance != int(data["balance"]):
		profile.balance = int(data["balance"])
		profile.emit_changed()


## One claim at a time. A lost answer proves nothing: the state is read again, and a chest that turns out
## to be open counts as opened. The server pays it once whatever comes from here.
func _on_claim_contracts(day: String) -> void:
	if _claiming:
		return
	if not _online_or_toast():
		online_events.ev_contracts_failed.emit()
		return
	_claiming = true
	var epoch := _epoch
	var request := _next_request()
	_log.info("claim_contracts", {"day": day})
	var data := await _client.rpc_async("bc_contracts_claim", {"day": day})
	if epoch != _epoch or _closing:
		return
	var coins := int(data.get("coins", 0))
	if data.has("error"):
		_log.warn("claim_failed", {"error": data["error"], "day": day})
		request = _next_request()
		data = await _client.rpc_async("bc_contracts")
		if epoch != _epoch or _closing:
			return
	# A concurrent read could have sampled the wallet on either side of the commit.
	_take_contracts(request, data)
	_claiming = false
	if request < maxi(_profile_at, _balance_at):
		_load_contracts()
	if contracts.is_ready() and contracts.day == day and contracts.chest == "claimed":
		_log.info("claimed", {"day": day, "coins": coins})
		online_events.ev_contracts_claimed.emit(coins)
		return
	if contracts.day == day:
		online_events.ev_toast.emit("Не удалось открыть сундук")
	online_events.ev_contracts_failed.emit()


func _on_add_friend(user_id: String) -> void:
	if _adding.has(user_id):
		return
	_adding[user_id] = true
	var epoch := _epoch
	var data := await _client.rpc_async("bc_add_friend", {"user_id": user_id})
	var state := _relation_in(data)
	if state.is_empty() and epoch == _epoch:
		# No word or an unclear one: only what the server has now counts.
		_log.warn("add_friend_unclear", {"error": data.get("error", "")})
		state = await _read_relation(user_id)
	_adding.erase(user_id)
	if epoch != _epoch or state not in ["sent", "friend"]:
		state = ""
	_log.info("add_friend", {"state": state})
	online_events.ev_friend_answer.emit(user_id, state)


func _on_load_relation(user_id: String, ask: int) -> void:
	var epoch := _epoch
	var state := await _read_relation(user_id)
	if epoch == _epoch:
		online_events.ev_relation.emit(user_id, state, ask)


## The relation as the server has it, "" = unknown.
func _read_relation(user_id: String) -> String:
	var state := _relation_in(await _client.rpc_async("bc_relation", {"user_id": user_id}))
	if not state.is_empty() or not _client.last_error.to_lower().contains("not found"):
		return state
	# An older server: only its list of friends tells.
	for friend: Dictionary in (await _client.rpc_async("bc_social")).get("friends", []):
		if str(friend.get("id", "")) == user_id:
			return {0: "friend", 1: "sent", 2: "incoming"}.get(int(friend.get("state", -1)), "")
	return ""


func _relation_in(data: Dictionary) -> String:
	return "" if data.has("error") else str(data.get("state", ""))


func _title_result(request: RefCounted, saved: bool) -> void:
	if request != null:
		online_events.ev_reward_title_result.emit(request, saved)
	elif saved:
		online_events.ev_title_saved.emit()
	else:
		online_events.ev_title_failed.emit()


func _on_equip(slot: String, key: String) -> void:
	var epoch := _epoch
	var data := await _client.rpc_async("bc_equip", {"slot": slot, "key": key})
	if epoch != _epoch:
		return
	if data.get("pass") is Dictionary:
		profile.season_pass = data["pass"]
		profile.emit_changed()
	else:
		if slot == "showcase":
			online_events.ev_toast.emit("Не удалось сохранить витрину")
		_refresh_profile()


func _on_set_title(title_id: String, request: RefCounted = null) -> void:
	var epoch := _epoch
	_title_at = _next_request()
	var ticket := _title_at
	var data := await _client.rpc_async("bc_set_title", {"id": title_id})
	if epoch != _epoch or ticket != _title_at:
		_title_result(request, false)
		return
	_title_at = _next_request()
	if data.has("error"):
		_log.warn("title_failed", {"error": data["error"]})
		_title_result(request, false)
		# It may have been saved with the answer lost.
		_refresh_profile()
		return
	profile.title = str(data.get("title", title_id))
	profile.title_auto = false
	profile.emit_changed()
	_log.info("title_saved", {"title": profile.title})
	_title_result(request, true)


func _on_set_avatar(avatar: int, request: RefCounted) -> void:
	var epoch := _epoch
	_avatar_at = _next_request()
	var ticket := _avatar_at
	var data := await _client.rpc_async("bc_set_avatar", {"id": avatar})
	if epoch != _epoch or ticket != _avatar_at:
		return
	_avatar_at = _next_request()
	if data.has("error"):
		_log.warn("avatar_failed", {"error": data["error"]})
		online_events.ev_avatar_failed.emit(request)
		# It may have been saved with the answer lost.
		_refresh_profile()
		return
	profile.avatar = int(data.get("avatar", avatar))
	profile.emit_changed()
	_log.info("avatar_saved", {"avatar": profile.avatar})
	online_events.ev_avatar_saved.emit(request)


func _on_edit_company(request: Dictionary) -> void:
	if not _online_or_toast():
		return
	var epoch := _epoch
	var result := await _client.rpc_async("bc_edit_company", request)
	if epoch != _epoch:
		return
	var error := str(result.get("error", ""))
	if not error.is_empty():
		var reasons := {"full": "В компании максимум 6 человек", "bad_name": "Проверьте название",
			"transfer_first": "Сначала передайте права", "stale": "Состав изменился. Попробуйте ещё раз",
			"not_owner": "Только для владельца", "bad_members": "Игрок недоступен"}
		online_events.ev_toast.emit(reasons.get(error, "Не удалось изменить компанию"))
	else:
		var messages := {"leave": "Вы вышли из компании", "close": "Компания закрыта",
			"transfer": "Права переданы", "add": "Друг добавлен", "rename": "Название изменено"}
		online_events.ev_toast.emit(messages.get(request.action, "Готово"))
	_on_load_social()


func _on_create_company(company_name: String, members: Array) -> void:
	if _creating_room or not _online_or_toast():
		return
	_creating_room = true
	var epoch := _epoch
	var data := await _client.rpc_async("bc_create_company", {"name": company_name, "members": members})
	_creating_room = false
	if epoch != _epoch:
		return
	if data.has("error"):
		online_events.ev_toast.emit("Не удалось создать компанию")
		return
	online_events.ev_company_created.emit(data["company"])
	_on_open_company(str(data["company"]["id"]))


func _on_invite(code: String, user_ids: Array, company_id: String) -> void:
	var data := await _client.rpc_async("bc_invite", {"code": code, "user_ids": user_ids, "company_id": company_id})
	if data.has("error"):
		online_events.ev_toast.emit("Комната закрыта")
		return
	online_events.ev_toast.emit(tr("Приглашения отправлены · %d") % int(data.get("sent", 0)))


func _on_report(user_id: String, reason: String, block: bool, seen: Dictionary) -> void:
	var data := await _client.rpc_async("bc_report", {"user_id": user_id, "reason": reason, "block": block,
		"name": seen.get("name", ""), "avatar": seen.get("avatar", 0)})
	_log.info("report", {"block": block, "error": data.get("error", "")})
	if data.has("error"):
		online_events.ev_toast.emit("Не удалось отправить жалобу")
	else:
		online_events.ev_toast.emit("Жалоба отправлена, игрок заблокирован" if block else "Жалоба отправлена")


func _on_load_blocked() -> void:
	var epoch := _epoch
	var data := await _client.rpc_async("bc_blocked", {})
	if epoch == _epoch:
		online_events.ev_blocked.emit(data)


func _on_unblock(user_id: String) -> void:
	var epoch := _epoch
	var data := await _client.rpc_async("bc_unblock", {"user_id": user_id})
	_log.info("unblock", {"error": data.get("error", "")})
	if epoch != _epoch:
		return
	online_events.ev_unblocked.emit(user_id, not data.has("error"))
	online_events.ev_toast.emit("Не удалось разблокировать игрока" if data.has("error") else "Игрок разблокирован")


const NAME_ERRORS := {
	"name_short": "Имя слишком короткое",
	"name_long": "Имя слишком длинное",
	"name_chars": "Только буквы, цифры, пробел, точка и дефис",
	"name_banned": "Такое имя нельзя",
}


func _on_set_name(player_name: String) -> void:
	if not online_link.is_online():
		online_events.ev_name_failed.emit("Нет связи с сервером")
		return
	var epoch := _epoch
	var data := await _client.rpc_async("bc_set_name", {"name": player_name})
	if epoch != _epoch:
		return
	if data.has("error"):
		_log.info("name_refused", {"error": data["error"]})
		online_events.ev_name_failed.emit(str(NAME_ERRORS.get(str(data["error"]), "Не удалось сохранить имя")))
		return
	profile.display_name = str(data.get("name", player_name))
	profile.named = true
	profile.emit_changed()
	_log.info("name_saved", {"length": profile.display_name.length()})
	online_events.ev_name_saved.emit(profile.display_name)


func _on_suggest_name() -> void:
	if not online_link.is_online():
		return
	var epoch := _epoch
	var data := await _client.rpc_async("bc_suggest_name")
	if epoch == _epoch and data.has("name"):
		online_events.ev_name_suggested.emit(str(data["name"]))


func _on_link_account(provider: String) -> void:
	var data := await _client.rpc_async("bc_link", {"provider": provider})
	if data.has("error"):
		online_events.ev_toast.emit(tr("Вход через %s появится в версии для магазина") % provider)


func _on_delete_account() -> void:
	var epoch := _epoch
	var data := await _client.rpc_async("bc_delete_account")
	if epoch != _epoch:
		return
	if data.has("error"):
		online_events.ev_toast.emit("Не удалось удалить аккаунт")
		return
	_log.info("account_deleted")
	if online_link.socket != null:
		online_link.socket.close()
	online_link.set_socket(null)
	_client.forget_device()
	_seen_unsent.clear()
	_save_unsent()
	_rewards_unsent.clear()
	_save_marks(REWARDS_SECTION, _rewards_unsent)
	_forget_session()
	profile.signed_in = false
	profile.season_pass = {}
	profile.cups = {}
	profile.emit_changed()
	online_events.ev_account_deleted.emit()
	_connect()
