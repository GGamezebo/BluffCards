class_name PathWindow
extends Control

## «Путь игрока»: the panel of the player and the way through the levels with their prizes. A window of the lobby's
## stack, full screen, with bars of its own. It reads the profile, asks the server only to put a prize on or take it off
## and never confirms rewards as seen. Only the city leans with the phone.

signal ev_play

@export var profile: PlayerProfile
@export var online_events: OnlineEvents
@export var looks: RewardSet
@export var log_settings: LogSettings
@export var tilt: Tilt
## Path of the city at a full lean, px; its picture has that much to spare.
@export var city_shift: Vector2 = Vector2(9.0, 5.0)
@export_group("Rows")
@export var step_scene: PackedScene
@export var now_scene: PackedScene
@export var card_scene: PackedScene
@export var range_scene: PackedScene
## Where the current level stands when the screen opens, share of the height of the list.
@export_range(0.0, 1.0) var start_share: float = 0.434
## Air between small marks that follow each other, px.
@export var step_air: float = 12.0
@export_group("Nodes")
@export var page: Control
@export var back: Button
@export var city: Control
@export var portrait: Portrait
@export var level_label: Label
@export var level_number: Label
@export var count: Label
@export var bar: XpBar
@export var prestige: Control
@export var prestige_label: Label
@export var club_title: Label
@export var info: Container
@export var list: Control
@export var scroll: ScrollContainer
@export var rows: Container
@export var play: Button
@export var empty: Control
@export var retry: Button
@export var preview: PathPreview
@export_group("Words")
@export var top_text: String = "Максимум"
@export var title_looks: Array[StringName] = [&"NoirPathClub", &"NoirPathClubLong"]

var _listener := EventListener.new()
var _log: LogChannel
var _user: String = ""
var _path: PlayerPath
var _unfolded: Dictionary[int, bool] = {}
## What the list was last built from: the same data leaves it alone.
var _built: String = ""
var _warming := false
## The prizes shown in the preview stand at this level.
var _looked: int = 0
var _asked: bool = false
## The answer the preview waits for; an answer to anything else is not its.
var _request: RefCounted
var _applying: Dictionary = {}
var _applying_on: bool = true
## The last one not confirmed: its answer may only have been lost.
var _unsure: bool = false


func _ready() -> void:
	_log = LogChannel.new("path", log_settings)
	play.pressed.connect(func() -> void: ev_play.emit())
	retry.pressed.connect(func() -> void: online_events.ev_refresh_profile.emit())
	preview.ev_apply.connect(_on_apply)
	preview.ev_closed.connect(_forget)
	visibility_changed.connect(_watch)
	resized.connect(_fit)
	setup(profile, online_events)
	_watch()


func _exit_tree() -> void:
	_listener.deinit()
	if tilt != null:
		tilt.watch(self, false)


func _process(_delta: float) -> void:
	city.offset_transform_position = -tilt.lean * city_shift


## The screen's own data instead of the shared default.
func setup(data: PlayerProfile, events: OnlineEvents) -> void:
	_listener.deinit()
	profile = data
	online_events = events
	_listener.add(profile.changed, _on_profile_changed)
	_listener.add(online_events.ev_reward_title_result, _on_result)
	_user = ""
	_on_profile_changed()


func on_window_enter() -> void:
	_asked = false
	_on_profile_changed()
	_log.info("open", {"level": profile.level, "rows": rows.get_child_count()})
	await place_current()
	if is_visible_in_tree() and _row_of(profile.level) != null:
		_row_of(profile.level).glint()


func on_window_exit() -> void:
	preview.close()


## «Назад» first leaves the preview. True = it was taken.
func on_window_back() -> bool:
	if not preview.is_open():
		return false
	preview.leave()
	return true


## The current level nearly in the middle, the nearest prize under it.
func place_current() -> void:
	await get_tree().process_frame
	await get_tree().process_frame # the list has its height only after the rows are laid out
	var row := _row_of(profile.level)
	if row != null:
		scroll.scroll_vertical = roundi(row.position.y + row.mark_y() - scroll.size.y * start_share)


func _on_profile_changed() -> void:
	if profile.user_id != _user:
		_user = profile.user_id
		_unfolded.clear()
		_built = ""
		preview.close()
	empty.visible = not profile.signed_in
	list.visible = profile.signed_in
	info.visible = profile.signed_in
	_show_player()
	if not profile.signed_in:
		preview.close()
		return
	_path = PlayerPath.of(profile, looks)
	_show_prestige()
	if is_visible_in_tree():
		_build()
		if _path.waits() and not _asked:
			_asked = true
			online_events.ev_refresh_profile.emit()
	elif _built.is_empty() and not _warming:
		_warm_rows()
	if preview.is_open():
		_follow_preview()


func _warm_rows() -> void:
	_warming = true
	await get_tree().process_frame
	_warming = false
	if profile.signed_in and not is_visible_in_tree() and _built.is_empty():
		_build(true)


func _show_player() -> void:
	portrait.portrait_id = profile.avatar
	level_number.text = str(profile.level)
	_size_level()
	var need := profile.level_xp_need if profile.level < PlayerPath.TOP else 0
	count.text = "%s / %s XP" % [Cards.chips(profile.level_xp), Cards.chips(need)] if need > 0 else top_text
	bar.setup(profile.level_xp, need)
	club_title.text = profile.club_title()
	club_title.visible = not club_title.text.is_empty()
	PathRow.fit(club_title, title_looks, club_title.custom_minimum_size.x)


## Three digits or a line about prestige under them take room: the level is written smaller.
func _size_level() -> void:
	var small := profile.level > 99 or prestige.visible
	level_label.theme_type_variation = &"NoirPathLevelSmall" if small else &"NoirPathLevel"
	level_number.theme_type_variation = &"NoirPathLevelNumberSmall" if small else &"NoirPathLevelNumber"


func _show_prestige() -> void:
	prestige.visible = _path.prestige_need > 0
	_size_level()
	prestige_label.text = "%s / %s" % [Cards.chips(profile.prestige), Cards.chips(_path.prestige_need)]


# ------------------------------------------------------------- list

func _build(warm := false) -> void:
	var data := _path.rows(_unfolded)
	var states := _path.prizes.keys().map(func(at: int) -> Array:
		return [at, _path.prizes[at].map(func(prize: Dictionary) -> Array: return [prize["key"], prize["state"]])])
	var key := str([_path.level, _path.left_xp, data, states])
	if key == _built and rows.get_child_count() == data.size():
		return
	_built = key
	var kept := scroll.scroll_vertical
	for child in rows.get_children():
		rows.remove_child(child)
		child.queue_free()
	var started := Time.get_ticks_usec()
	var above := 0.0
	var last: PathRow
	for item in data:
		var row := _make(item)
		row.axis.offset_top = above
		above = row.overhang
		if row is PathStep and row.level != _path.level and (last is PathStep or last is PathRange):
			row.push_down(step_air)
		last = row
		row.ev_tapped.connect(_on_row.bind(item))
		if warm and Time.get_ticks_usec() - started >= 2000:
			await get_tree().process_frame
			if not is_instance_valid(row) or row.get_parent() != rows or key != _built or not profile.signed_in:
				return
			started = Time.get_ticks_usec()
	_keep_scroll.call_deferred(kept)


func _keep_scroll(at: int) -> void:
	scroll.scroll_vertical = at


func _make(item: Dictionary) -> PathRow:
	if item.has("from"):
		var span := range_scene.instantiate() as PathRange
		rows.add_child(span)
		span.setup(item["from"], item["to"], item["open"])
		return span
	var at: int = item["level"]
	var current := at == _path.level
	if _path.prizes.has(at):
		var card := card_scene.instantiate() as PathCard
		rows.add_child(card)
		card.setup(at, _path.prizes[at], current, _path.left_xp if at == _path.level + 1 else 0)
		return card
	var step := (now_scene if current else step_scene).instantiate() as PathStep
	rows.add_child(step)
	step.setup(at)
	return step


func _row_of(level: int) -> PathRow:
	for row: PathRow in rows.get_children():
		if row.level == level and not row is PathRange:
			return row
	return null


func _on_row(item: Dictionary) -> void:
	if item.has("from"):
		for step in range(item["from"], item["to"] + 1):
			if item["open"]:
				_unfolded.erase(step)
			else:
				_unfolded[step] = true
		_build.call_deferred() # the row is still inside its own press
		return
	_looked = item["level"]
	_log.info("look", {"level": _looked, "prizes": _path.prizes[_looked].size()})
	preview.open(_path.prizes[_looked], profile.avatar, profile.display_name, profile.title_choice)


# ------------------------------------------------------------- putting on

func _on_apply(prize: Dictionary, on: bool) -> void:
	_request = RefCounted.new()
	_applying = prize
	_applying_on = on
	_unsure = false
	_log.info("apply", {"reward": prize["key"], "on": on})
	(prize["look"] as RewardLook).apply(online_events, prize["id"] if on else "", _request)


func _on_result(request: RefCounted, saved: bool) -> void:
	if request != _request or _request == null:
		return
	_request = null
	if saved:
		preview.close()
	else:
		_unsure = true
		preview.fail()


func _follow_preview() -> void:
	var prizes: Array = _path.prizes.get(_looked, [])
	if prizes.is_empty():
		preview.close()
		return
	if _unsure and _is_done():
		preview.close() # It was saved, only the answer was lost.
		return
	preview.refresh(prizes, profile.title_choice)


func _is_done() -> bool:
	var look := _applying["look"] as RewardLook
	return look.is_applied(profile, _applying["id"]) if _applying_on else not look.is_worn(profile, _applying["id"])


func _forget() -> void:
	_request = null
	_applying = {}
	_unsure = false


# ------------------------------------------------------------- place

func _watch() -> void:
	var on := tilt != null and is_visible_in_tree()
	set_process(on)
	if tilt != null:
		tilt.watch(self, on)


## The bars keep out of the cut-outs of the device; the cloth goes under them.
func _fit() -> void:
	if not is_inside_tree() or not OS.has_feature("mobile"):
		return
	var safe := DisplayServer.get_display_safe_area()
	var window := DisplayServer.window_get_size()
	if safe.has_area() and window.y > 0:
		page.offset_top = safe.position.y * get_viewport_rect().size.y / window.y
		page.offset_bottom = -(window.y - safe.end.y) * get_viewport_rect().size.y / window.y
