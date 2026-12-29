extends IScene

## App/Online/Match context: one server table from joining to leaving.
## Mounted on `ev.join_match` ({"match_id", optional "mode"/"fee" of a public search}), unmounted on
## `ev.open_menu` / `ev.close_match`, so leaving a table is never another scene's job.
## Puts every server view into `TableView`, re-emits it on `MatchEvents` and opens the screen the
## table needs (Search / Room / Table / Watch / Result). Screens send intents back through `MatchEvents`.

## Both show the table scene: from the own seat, or watching a game the player has left.
const TABLE_SCREENS: Array[String] = ["ev.open_table", "ev.open_watch"]

@export var match_events: MatchEvents
@export var online_events: OnlineEvents
@export var online_link: OnlineLink
@export var table_view: TableView
@export var notices: Notices
@export var log_settings: LogSettings

## How long «the game goes on without you» stays true enough to tell.
@export var leave_news_sec: float = 120.0

var _listener := EventListener.new()
var _socket_listener := EventListener.new()
var _log: LogChannel
var _match_id: String = ""
var _request: Dictionary = {}
var _screen: String = ""
var _joined: bool = false
var _leaving: bool = false
var _profile_synced: bool = false
var _finish_timeout: Tween
## The new table of a rematch still waits for its people: the result stays on screen.
var _reserved: bool = false
## Asked once to move to the new table.
var _moving: bool = false


func initialize(data: Dictionary) -> void:
	_log = LogChannel.new("match", log_settings)
	_match_id = str(data.get("match_id", ""))
	_request = data.duplicate()
	_reserved = bool(data.get("rematch", false))
	if not _reserved:
		table_view.set_view({})
	table_view.entrance_events.clear()
	_listener.add(match_events.ev_intent, _send)
	_listener.add(match_events.ev_leave, _leave)
	_listener.add(match_events.ev_table_finished, _finish_table)
	_listener.add(online_link.ev_socket_changed, _on_socket_changed)
	_log.info("open", {"match": _match_id})
	if _match_id.is_empty():
		return
	if online_link.socket != null:
		_bind(online_link.socket)
		_join()


func deinit() -> void:
	_cancel_finish()
	_log.info("close", {"match": _match_id, "joined": _joined})
	_listener.deinit()
	_socket_listener.deinit()
	if _joined and online_link.socket != null and online_link.socket.is_connected_to_host():
		online_link.socket.leave_match_async(_match_id)
	_joined = false
	super.deinit()


func _bind(socket: NakamaSocket) -> void:
	_socket_listener.clear()
	_socket_listener.add(socket.received_match_state, _on_match_state)


func _join() -> void:
	var socket := online_link.socket
	var result: NakamaAsyncResult = await socket.join_match_async(_match_id)
	if _hfsm == null:
		return
	if result.is_exception():
		var message := str(result.get_exception().message)
		_log.warn("join_failed", {"match": _match_id, "error": message})
		if message.contains("table_full") and _request.has("mode"):
			online_events.ev_find_table.emit(str(_request["mode"]), int(_request.get("size", 0)), int(_request.get("fee", 0)))
			return
		online_events.ev_toast.emit(MatchOps.error_text("not_enough_chips") if message.contains("not_enough_chips") else "Стол больше недоступен")
		online_events.ev_find_failed.emit()
		add_event("ev.open_menu")
		return
	_joined = true
	_log.info("joined", {"match": _match_id})
	match_events.ev_connection.emit(true)


func _on_socket_changed(online: bool) -> void:
	if not online:
		_joined = false
		_log.warn("connection_lost", {"match": _match_id})
		match_events.ev_connection.emit(false)
		return
	_bind(online_link.socket)
	_join()


func _on_match_state(state: NakamaRTAPI.MatchData) -> void:
	if state.match_id != _match_id:
		return
	var parsed: Variant = JSON.parse_string(state.data)
	if not parsed is Dictionary:
		_log.warn("bad_message", {"op": state.op_code})
		return
	match state.op_code:
		MatchOps.VIEW:
			var view: Dictionary = parsed.get("view", {})
			var events: Array = parsed.get("events", [])
			_reserved = bool(view.get("reserved", false))
			if _reserved:
				_log.debug("rematch_waits", {"match": _match_id})
				return
			if not _screen_for(view) in TABLE_SCREENS:
				table_view.entrance_events.clear()
			if not _screen in TABLE_SCREENS and events.any(func(e: Dictionary) -> bool: return str(e.get("t", "")) == "deal"):
				table_view.entrance_events = events.duplicate(true)
			table_view.set_view(view)
			match_events.ev_view.emit(view, events)
			_log.debug("view", {"phase": view.get("phase", ""), "events": events.size()})
			_sync_profile(view)
			_route(view)
			if not table_view.rematch().is_empty():
				_on_rematch()
		MatchOps.REMATCH_STATE:
			if table_view.phase() == "finished" and str(parsed.get("game", "")) == str(table_view.data.get("game", "")):
				table_view.data["rematch"] = parsed
				_on_rematch()
		MatchOps.REACTION:
			match_events.ev_reaction.emit(parsed)
		MatchOps.ERROR:
			var code := str(parsed.get("error", ""))
			_log.info("server_error", {"code": code})
			if code == "rematch_empty" and _reserved and not _leaving:
				_leaving = true
				online_events.ev_toast.emit("Реванш не собрался")
				add_event("ev.open_menu")
				return
			match_events.ev_error.emit(code)


## Tells the result; once the new match exists and the player is carried there, opens it.
func _on_rematch() -> void:
	match_events.ev_rematch.emit()
	var rematch := table_view.rematch()
	var next := str(rematch.get("match", ""))
	if str(rematch.get("state", "")) != "started" or next.is_empty() or _moving or _leaving:
		return
	_moving = true
	_log.info("rematch", {"match": _match_id, "next": next})
	online_events.ev_open_rematch.emit(next)


## Chips change at the paid seat and at the final prizes: refresh the lobby balance then.
func _sync_profile(view: Dictionary) -> void:
	var finished := str(view.get("phase", "")) == "finished"
	if (int(view.get("fee", 0)) > 0 and not _profile_synced) or finished:
		_profile_synced = true
		online_events.ev_refresh_profile.emit()


func _route(view: Dictionary) -> void:
	var target := _screen_for(view)
	if target != "ev.open_result":
		_cancel_finish()
	if target == _screen:
		return
	if target == "ev.open_result" and _screen in TABLE_SCREENS and match_events.ev_finish_table.has_connections():
		if _finish_timeout == null and not _leaving:
			# A lost animation callback must never strand a player at a finished table.
			_finish_timeout = create_tween()
			_finish_timeout.tween_interval(10.0)
			_finish_timeout.tween_callback(_finish_table)
			match_events.ev_finish_table.emit()
		return
	_open_screen(target, view)


func _cancel_finish() -> void:
	if _finish_timeout != null:
		_finish_timeout.kill()
		_finish_timeout = null


func _finish_table() -> void:
	if _finish_timeout == null or _leaving:
		return
	_cancel_finish()
	if _screen_for(table_view.data) == "ev.open_result":
		_open_screen("ev.open_result", table_view.data)


func _open_screen(target: String, view: Dictionary) -> void:
	_screen = target
	_log.info("screen", {"event": target, "phase": view.get("phase", ""), "kind": view.get("kind", "")})
	add_event(target)


func _screen_for(view: Dictionary) -> String:
	var kind := str(view.get("kind", "public"))
	var phase := str(view.get("phase", "waiting"))
	var seated := int(view.get("me", -1)) >= 0
	var playing := "ev.open_table" if seated else "ev.open_watch"
	if kind == "public":
		if phase == "waiting":
			return "ev.open_search"
		return "ev.open_result" if phase == "finished" else playing
	# Guests of a friends room who had no seat in this game wait in the room.
	if phase == "waiting" or int(view.get("own", view.get("me", -1))) < 0:
		return "ev.open_room"
	return "ev.open_result" if phase == "finished" else playing


func _send(op: int, payload: Dictionary) -> void:
	if online_link.socket == null or not _joined:
		match_events.ev_error.emit("offline")
		return
	_log.debug("intent", {"op": op})
	online_link.socket.send_match_state_async(_match_id, op, JSON.stringify(payload))


func _leave(window: String) -> void:
	if _leaving:
		return
	_leaving = true
	_cancel_finish()
	var phase := table_view.phase()
	if _joined and (phase != "finished" or _reserved):
		_send(MatchOps.LEAVE, {})
	_log.info("leave", {"match": _match_id, "phase": phase, "cost": table_view.leave_cost(), "watching": table_view.is_watching()})
	if phase in ["playing", "interlude"] and table_view.me() >= 0:
		notices.push("Вы сдались. Итог турнира появится в «Играх»" if table_view.leave_cost() == "surrender" else "Партия идёт без вас. Результат появится в «Играх»", "games", leave_news_sec)
	add_event("ev.open_menu", {"window": window})
