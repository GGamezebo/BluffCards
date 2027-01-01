extends IScene

## Dev tools over every screen (state App/Dev/DevTools): the wrench opens `DevDialog` with the commands of the own
## account (RPC bc_dev, server/ts/src/dev.ts) and the colours of the tournament halls. Shown only while the server runs
## with its dev flag. It works from outside through the shared Resources: no screen knows that it exists.

const GiftPreview = preload("res://src/game/scenes/dev/gift_preview.gd")
const SeasonPreview = preload("res://src/game/scenes/dev/season_preview.gd")
const GIFT_PREVIEW := preload("res://src/game/scenes/dev/gift_preview.tscn")

@export var profile: PlayerProfile
@export var online_events: OnlineEvents
@export var online_link: OnlineLink
@export var table_view: TableView
@export var club_gift: ClubGift
@export var log_settings: LogSettings
@export_group("Nodes")
@export var open_button: Button
@export var dialog: DevDialog
@export var season: SeasonPreview
@export var reward_show: RewardShow

var _listener := EventListener.new()
var _log: LogChannel
## Account whose dev flag was asked for, "" = none.
var _asked := ""
var _gift: GiftPreview


func initialize(_data: Dictionary) -> void:
	_log = LogChannel.new("dev", log_settings)
	reward_show.setup(profile, online_events)
	_listener.add(profile.changed, _on_profile_changed)
	_listener.add(open_button.pressed, _open)
	_listener.add(dialog.ev_command, send)
	_listener.add(dialog.ev_preview_gift, _preview_gift)
	_listener.add(dialog.ev_preview_season, func(index: int) -> void:
		dialog.close()
		season.preview(index))
	_allow(false)
	_on_profile_changed()


func deinit() -> void:
	_listener.deinit()
	_allow(false)
	super.deinit()


## One command; the profile is read again before the answer is shown. Returns the server's refusal, "" = none.
func send(op: String, value: int) -> String:
	var user := profile.user_id
	var level := profile.level
	var error := str((await _rpc("bc_dev", {"op": op, "value": value})).get("error", ""))
	var fresh := await _rpc("bc_profile")
	_log.info("command", {"op": op, "value": value, "error": error})
	dialog.release()
	if user != profile.user_id or not profile.signed_in:
		return error
	if not fresh.has("error"):
		fresh.erase("unseen_games") # Online counts the unsent marks of this device in.
		profile.apply(fresh)
		_allow(fresh.get("dev", false) == true)
		if op != "rewards":
			online_events.ev_refresh_profile.emit() # Contracts and the gift of the day.
	_show_answer(op, error, level)
	return error


func _show_answer(op: String, error: String, level: int) -> void:
	if op == "season_test" and error == "already_paid":
		online_events.ev_toast.emit("Тестовая награда уже получена")
	elif not error.is_empty():
		online_events.ev_toast.emit("Dev: сервер отказал · %s" % error)
	elif op == "season_test":
		dialog.close()
		season.paid()
	elif op == "newcomer":
		online_events.ev_toast.emit("Вы новичок · перезапустите игру")
	elif op == "rewards" or profile.level > level:
		dialog.close()
		if op == "rewards":
			reward_show.show_waiting()
		else:
			reward_show.show_level(profile.level)
		# Told here: the lobby need not offer the same ones under this window.
		online_events.ev_rewards_seen.emit(profile.new_rewards.duplicate())


func _rpc(id: String, payload: Dictionary = {}) -> Dictionary:
	if online_link.client == null:
		return {"error": "offline"}
	return await online_link.client.rpc_async(id, payload)


func _on_profile_changed() -> void:
	if not profile.signed_in:
		_asked = ""
		_allow(false)
		return
	if profile.user_id != _asked:
		_allow(false)
		_ask()
	if dialog.visible:
		dialog.refresh(profile)
	if _gift != null and not profile.active_match.is_empty():
		_gift.close()


func _ask() -> void:
	var user := profile.user_id
	_asked = user
	var answer := await _rpc("bc_profile")
	if user != _asked:
		return
	if answer.has("error"):
		_asked = "" # Asked again on the next change of the profile.
		return
	_allow(answer.get("dev", false) == true)


func _allow(on: bool) -> void:
	open_button.visible = on
	if on:
		dialog.halls.start()
		return
	dialog.halls.stop()
	dialog.close()
	season.close()
	if _gift != null:
		_gift.close()


func _open() -> void:
	dialog.halls.choose_hall(_hall())
	dialog.open_tools(profile)


## The paid hall on screen in ascending fee order, -1 = none.
func _hall() -> int:
	if table_view.data.is_empty() or table_view.kind() != "public" or table_view.mode() != "series":
		return -1
	var fees := profile.fees.duplicate()
	fees.sort()
	return fees.find(table_view.fee())


func _preview_gift(mode: String, day: int) -> void:
	_gift = GIFT_PREVIEW.instantiate() as GiftPreview
	dialog.close()
	add_child(_gift)
	_gift.ev_closed.connect(_end_gift, CONNECT_ONE_SHOT)
	_gift.preview(mode, day, club_gift, open_button)


func _end_gift() -> void:
	_gift.queue_free()
	_gift = null
	if open_button.visible and profile.active_match.is_empty():
		dialog.open_tools(profile)
