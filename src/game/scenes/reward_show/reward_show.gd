class_name RewardShow
extends Control

## The window «Новый уровень» with the profile and the server behind it: which rewards wait (`profile.new_rewards`),
## putting one on, the confirmation of what was really on screen. The result and the lobby hold one each and decide
## when; the player closing the window confirms all it held; a reward confirmed in one of them is gone from the profile, so the other never tells of it again.

signal ev_closed

@export var profile: PlayerProfile
@export var online_events: OnlineEvents
@export var looks: RewardSet
@export var log_settings: LogSettings
@export var window: LevelUp
@export var sfx: SfxPlayer
@export var level_cue: SfxCue
@export_group("Words")
@export var level_title: String = "Новый уровень"
@export var one_title: String = "Новая награда"
@export var many_title: String = "Новые награды"
@export var failed_text: String = "Не сохранилось. Попробуйте ещё раз"

var _listener := EventListener.new()
var _log: LogChannel
var _user: String = ""
## What the open window shows: items of `profile.level_items`.
var _items: Array[Dictionary] = []
## Keys of `_items` not confirmed yet.
var _untold: Array[String] = []
## Key of the reward on its way to the server, "" = none.
var _request: RefCounted
var _applying: String = ""
## The last one the server did not confirm: its answer may only have been lost.
var _unsure: String = ""


func _ready() -> void:
	_log = LogChannel.new("rewards", log_settings)
	setup(profile, online_events)


## The screen's own data instead of the shared default.
func setup(data: PlayerProfile, events: OnlineEvents) -> void:
	_listener.deinit()
	profile = data
	online_events = events
	_listener.add(window.ev_accent, func() -> void: sfx.play(level_cue))
	_listener.add(window.ev_shown, _on_shown)
	_listener.add(window.ev_apply, _on_apply)
	_listener.add(window.ev_later, _tell_rest)
	_listener.add(window.ev_closed, func() -> void: ev_closed.emit())
	_listener.add(online_events.ev_reward_title_result, _on_result)
	_listener.add(profile.changed, _on_profile_changed)


func _exit_tree() -> void:
	_listener.deinit()


func is_open() -> bool:
	return window.is_open()


## Rewards this version can show and nobody has seen yet, the lowest level first.
func waiting() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for item in profile.level_items + profile.level_grants:
		if RewardSet.key_of(item) in profile.new_rewards and not looks.words_of(item).is_empty():
			out.append(item)
	var order := out.duplicate() # The sort is not stable: prizes of one level keep the order of the server.
	out.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		var by := int(a.get("level", 0)) - int(b.get("level", 0))
		return by < 0 or by == 0 and order.find(a) < order.find(b))
	return out


func show_level(level: int) -> void:
	_open(level_title, level)


## Rewards of levels passed earlier. False = there are none.
func show_waiting() -> bool:
	var count := waiting().size()
	if count > 0:
		_open(one_title if count == 1 else many_title, 0)
	return count > 0


func close() -> void:
	window.close()


func _open(heading: String, level: int) -> void:
	_user = profile.user_id
	_items = waiting()
	_untold.assign(_items.map(RewardSet.key_of))
	_applying = ""
	_unsure = ""
	var rows: Array[Dictionary] = []
	for item in _items:
		var look := looks.look_of(str(item["kind"]))
		var id := str(item["id"])
		rows.append({"key": RewardSet.key_of(item), "level": int(item.get("level", 0)), "caption": tr(look.caption),
			"words": look.words_of(item), "action": tr(look.action), "sign": look.picture(id),
			"picture": null if look.on_portrait else look.picture(id), "preview": look.preview})
	window.open(tr(heading), level, profile.avatar, rows)
	_log.info("open", {"level": level, "rewards": rows.size()})


func _on_shown(keys: Array[String]) -> void:
	if profile.user_id == _user:
		_untold.assign(_untold.filter(func(key: String) -> bool: return not key in keys))
		online_events.ev_rewards_seen.emit(keys)


## The player leaves the window by themselves: the tokens not opened are not offered again («Путь игрока» keeps
## them all). A window closed by something else leaves them waiting.
func _tell_rest() -> void:
	if not _untold.is_empty():
		_on_shown(_untold.duplicate())


func _on_apply(key: String) -> void:
	_request = RefCounted.new()
	_applying = key
	_unsure = ""
	var item := _item(key)
	_log.info("apply", {"reward": key})
	looks.look_of(str(item["kind"])).apply(online_events, str(item["id"]), _request)


func _on_result(request: RefCounted, saved: bool) -> void:
	if request != _request or not window.is_open() or profile.user_id != _user:
		return
	_request = null
	if saved:
		_on_saved()
	else:
		_on_failed()


func _on_saved() -> void:
	if _applying.is_empty():
		return
	_applying = ""
	window.close()
	_tell_rest()


func _on_failed() -> void:
	if _applying.is_empty():
		return
	_unsure = _applying
	_applying = ""
	window.fail(tr(failed_text))


func _on_profile_changed() -> void:
	if not window.is_open():
		return
	if profile.user_id != _user or not profile.signed_in:
		_applying = ""
		window.close()
		return
	if not _unsure.is_empty():
		var item := _item(_unsure)
		if looks.look_of(str(item["kind"])).is_applied(profile, str(item["id"])):
			_unsure = ""
			window.close()
			_tell_rest()


func _item(key: String) -> Dictionary:
	for item in _items:
		if RewardSet.key_of(item) == key:
			return item
	return {}
