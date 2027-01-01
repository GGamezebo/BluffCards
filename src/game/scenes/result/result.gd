extends IScene

const ChipFlight = preload("res://src/ui/components/chip_flight/chip_flight.gd")

## «Итог стола» (concept/design «final»): winners, places, chips, «уважение» to the opponents,
## «Ещё раз» (same format again / back to the friends room) and «На главную».
## The same screen shows a finished game from «Игры» (App/Lobby/Record): payload {"record": GameRecord.data}.
## Then it draws its own copy of a view, never the shared live one, talks to no match, pays nothing
## again and closes with `ev.close_record` {"window": "" back to the list | "home" | "tournaments" | "friends"}.

@export var table_view: TableView
@export var match_events: MatchEvents
@export var online_events: OnlineEvents
@export var profile: PlayerProfile
@export var log_settings: LogSettings
## Shown when the scene runs alone (F6).
@export var demo_view: TableView
@export var app_bar: AppBar
@export var frame: Control
@export var crown: TextureRect
@export var halo: TextureRect
## The own (or the winners') face and words: side by side, or one under the other on a roomy screen.
@export var hero: BoxContainer
@export var winner_faces: Container
@export var winner_names: Label
@export var winner_sub: Label
@export var level_badge: LevelBadge
## What the game gave to the player's level (`result.progress`).
@export var experience: XpStrip
## Its place under the name, kept while the numbers of a live result may still come.
@export var experience_room: Control
@export var places_box: VBoxContainer
@export var coins_line: Control
@export var headers: Container
@export var award: Label
@export var again_button: Button
@export var home_button: Button
## «Реванш» in the row of `again_button`, which becomes «Новый стол» beside it.
@export var rematch: RematchBar
## When the game ended; only for a game from «Игры».
@export var date_label: Label
## «Момент партии» under the places: shown only when the final view carries `result.moment`.
@export var moment_block: MomentBlock
## Looks of «Бонусы мастерства»; every row shows what its player earned (`result.awards`).
@export var award_set: AwardSet
## The rarest award of a table that has just ended glints once, this long after the arrival.
@export var rarest_delay_sec: float = 1.3
@export var avatar_scene: PackedScene
@export var line_scene: PackedScene
@export_group("Sound")
@export var sfx: SfxPlayer
## First place / any other place of the local player (watchers hear nothing).
@export var win_cue: SfxCue
@export var lose_cue: SfxCue
## Won chips pour out this long after the first note.
@export var flying: Array[TextureRect]
@export var payout_cue: SfxCue
@export var payout_delay_sec: float = 0.95
## A contract of the day is done: once per result, however many it has finished.
@export var contract_cue: SfxCue
## The experience bar moves. (A new level sounds in `reward_show`.)
@export var xp_cue: SfxCue
## Somebody calls for a rematch.
@export var call_cue: SfxCue
@export_group("Experience")
## The bar moves after the place has been read.
@export var xp_delay_sec: float = 0.55
## The window «Новый уровень», over the live result only, once the bar stands still.
@export var reward_show: RewardShow
## It waits this long for the profile with the rewards of the new level; without an answer it says the level alone and
## the rewards are told in the lobby.
@export var rewards_wait_sec: float = 2.0
@export_group("Contracts")
@export var contracts: DailyContracts
## Everything over the background: hidden while «Контракты дня» are open over it.
@export var content: Control
## The bars move after the place and the bonuses have been read.
@export var contracts_delay_sec: float = 0.85
## Results whose progress has been played on this device (`ContractMarks`).
@export var marks_path: String = "user://contracts.cfg"
@export_group("Wide screen")
## PC: the same blocks in two columns. A narrow window never sees it.
@export var wide: ResultWide
@export var column: CenterColumn
@export var paper: Control
@export var action_dock: PanelContainer

var _listener := EventListener.new()
var _log: LogChannel
var _respected: Array[int] = []
## Rows opened by the player (seats): a repeated view rebuilds the rows as they were.
var _open_rows: Dictionary[int, bool] = {}
var _arrival: Tween
var _payout: Tween
var _glint: Tween
@onready var scroll: ScrollContainer = $Column/Frame/Paper/Scroll
@onready var _phone_box: Container = $Column/Frame/Paper/Scroll/Box
@onready var _title: Label = $Column/Frame/Paper/Scroll/Box/Title
## Blocks of the phone column from top to bottom, as the scene has them.
@onready var _blocks: Array[Node] = _phone_box.get_children()
@onready var _phone_fan_width: float = moment_block.max_fan_width
var _is_wide: bool = false
@onready var personal_stats := $Column/Frame/Paper/Scroll/Box/Winners/Details/PersonalStats
@onready var personal_awards: AwardStrip = $Column/Frame/Paper/Scroll/Box/Winners/Details/Awards
@onready var contract_strip: ContractStrip = $Column/Frame/Paper/Scroll/Box/Winners/Details/Contracts
var _contracts_waited: bool = false
## The final result has been on screen without its experience: the server may still save it.
var _xp_waited: bool = false
## The server sent numbers that cannot be shown; said once in the log.
var _xp_refused: bool = false
var _contract_heard: bool = false
var _opened_at: int = 0
## The new level whose window has not opened yet, 0 = none.
var _new_level: int = 0
var _level_wait: Tween
## The player is on the way to another screen: nothing opens any more.
var _leaving: bool = false
## The game on screen: views of the next one belong to the table.
var _game: String = ""
## «Реванш не собрался» has been said.
var _missed_told: bool = false
## Where the player goes once the server has taken the own vote back.
var _way_out: Callable
## The game from «Игры» on screen, null for the table that has just ended.
var _record: GameRecord
@onready var club_card: ClubCard = $ClubCard
var _contact := ""
var _relation_request := 0
var _pending_friends := {}
var _relations := {}


func initialize(data: Dictionary) -> void:
	_log = LogChannel.new("result", log_settings)
	if data.get("demo", false):
		table_view.set_view(demo_view.data.duplicate(true))
	if data.has("record"):
		_record = GameRecord.new(data["record"])
		table_view = TableView.new()
		table_view.set_view(_record.to_view())
		home_button.text = "Назад"
		date_label.text = GameRecord.when_text(int(_record.data.get("ended", 0)))
	else:
		_game = str(table_view.data.get("game", ""))
		_listener.add(match_events.ev_view, func(v: Dictionary, _e: Array) -> void:
			if str(v.get("game", "")) == _game:
				_render())
		_listener.add(match_events.ev_rematch, _show_rematch)
		_listener.add(match_events.ev_error, _on_error)
		_listener.add(match_events.ev_connection, _on_connection)
		_listener.add(rematch.ev_vote, _on_vote)
		_listener.add(rematch.ev_called, func() -> void: sfx.play(call_cue))
		_listener.add(rematch.ev_unlocked, _on_unlocked)
	date_label.visible = _record != null
	_opened_at = Time.get_ticks_msec()
	_listener.add(contracts.changed, contract_strip.show_glow)
	experience.badge = level_badge
	_listener.add(experience.ev_fill, func() -> void: sfx.play(xp_cue))
	reward_show.setup(profile, online_events)
	_listener.add(experience.ev_rested, _on_experience_rested)
	_listener.add(reward_show.ev_closed, func() -> void: contract_strip.held = false)
	_listener.add(contract_strip.ev_done, _on_contract_done)
	_listener.add(contract_strip.pressed, func() -> void: add_event("ev.open_contracts", {"from": "result"}))
	_listener.add(again_button.pressed, _on_again)
	_listener.add(online_events.ev_find_failed, func() -> void:
		again_button.disabled = false
		rematch.call_button.disabled = false
		_leaving = false
		_open_level())
	_listener.add(club_card.ev_friend, _request_friend)
	_listener.add(club_card.ev_closed, func() -> void:
		_contact = ""
		_open_level())
	_listener.add(online_events.ev_relation, _on_relation)
	_listener.add(online_events.ev_friend_answer, _friend_answer)
	_listener.add(home_button.pressed, _close)
	_listener.add(profile.changed, func() -> void:
		app_bar.set_balance(profile.balance)
		_open_level())
	app_bar.set_balance(profile.balance)
	_listener.add(app_bar.ev_home, _close.bind("home"))
	# No inactive account affordance after a match: return to the lobby first.
	app_bar.account_button.hide()
	_listener.add(frame.resized, _fit_standings)
	_listener.add(column.resized, _follow_width.call_deferred)
	_fit_width()
	_render()
	var res := table_view.result()
	var place := int(res.get("place", 0))
	_arrive(place)
	if _record == null and res.get("final", false):
		_glint_rarest(res)
	if _record == null:
		_play_outcome(place, int(res.get("coins", 0)) if table_view.kind() == "public" else 0)
	elif _record.is_unseen():
		_play_outcome(place, 0)
	if (_record == null or _record.is_unseen()) and table_view.own_seat() >= 0 and res.get("final", false):
		online_events.ev_game_seen.emit(str(table_view.data.get("game", "")))
	_log.info("open", {"record": _record != null, "place": res.get("place", 0), "coins": res.get("coins", 0), "kind": table_view.kind(), "moment": res.has("moment")})


## Only the first view stages the arrival. Presence updates can rebuild the rows underneath it.
func _arrive(place: int) -> void:
	var won := place == 1
	_arrival = create_tween().set_parallel().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	frame.modulate.a = 0.18
	_arrival.tween_property(frame, "modulate:a", 1.0, 0.26)
	for item: Control in [winner_faces, winner_names, winner_sub, places_box, coins_line, headers]:
		var delay := 0.08
		if item == places_box or item == headers:
			delay = 0.26 if won else 0.14
		elif item == coins_line:
			delay = 0.34 if won else 0.18
		elif item != winner_faces:
			delay = 0.16 if won else 0.1
		item.modulate.a = 0.0
		_arrival.tween_property(item, "modulate:a", 1.0, 0.32 if won else 0.22).set_delay(delay)
	if won and profile.equipped("effect") == "effect:gold":
		_arrival.tween_property(halo, "scale", Vector2.ONE, 0.6).from(Vector2.ONE * 0.4)
		halo.modulate = Color(1.8, 1.35, 0.55)
	if won or (table_view.mode() == "series" and table_view.kind() == "public" and place in [2, 3]):
		_arrival.tween_property(halo, "modulate:a", 0.82, 0.32)
		_arrival.tween_property(halo, "modulate:a", 0.19, 0.46).set_delay(0.32)
		_arrival.tween_property(crown, "position:y", 0.0, 0.48).from(-22.0).set_trans(Tween.TRANS_CUBIC)


func _follow_width() -> void:
	if is_inside_tree() and not _leaving and _fit_width():
		_render()


## Moves the blocks between the phone column and the two columns of a PC window. True = they have moved.
func _fit_width() -> bool:
	var on := column.size.x >= column.wide_min_width
	if on == _is_wide:
		return false
	_is_wide = on
	for block in _blocks:
		var home: Container = _phone_box
		if on:
			home = wide.hero_slot if block.name == "Winners" else (wide.title_slot if block in [_title, date_label] else wide.table_slot)
		block.reparent(home, false)
	action_dock.reparent(wide.dock_slot if on else frame, false)
	action_dock.theme_type_variation = &"NoirClear" if on else &"NoirDock"
	paper.visible = not on
	wide.visible = on
	# The fan is laid out once per moment: made anew for the other width.
	moment_block.clear()
	moment_block.max_fan_width = wide.fan_width if on else _phone_fan_width
	moment_block.watch_window = wide.scroll if on else scroll
	winner_faces.visible = not on
	personal_stats.explain_on_hover(on)
	return true


func _send_chips(duration: float) -> void:
	if not coins_line.is_visible_in_tree() or not app_bar.balance_label.is_visible_in_tree() or reward_show.is_open():
		return
	var start := award.get_global_rect().get_center()
	var end := app_bar.balance_label.get_global_rect().get_center()
	if start.y <= end.y or duration <= 0:
		return
	var flight := create_tween().set_parallel()
	for i in flying.size():
		ChipFlight.add(flight, flying[i], start, end, Vector2((i - 1) * 70, -45), i * 0.045, duration)


func _play_outcome(place: int, coins: int) -> void:
	if place > 0:
		sfx.play(win_cue if place == 1 else lose_cue)
	if _payout != null:
		_payout.kill()
	if place > 0 and coins > 0 and is_inside_tree():
		_payout = create_tween().set_trans(Tween.TRANS_SINE)
		var duration := minf(0.48, payout_delay_sec)
		_payout.tween_interval(payout_delay_sec - duration * ChipFlight.CONTACT)
		_payout.tween_callback(_send_chips.bind(duration))
		_payout.tween_interval(duration * ChipFlight.CONTACT)
		_payout.tween_callback(sfx.play.bind(payout_cue))
		_payout.tween_property(coins_line, "modulate", Color(1.35, 1.16, 0.68), 0.14)
		_payout.tween_property(coins_line, "modulate", Color.WHITE, 0.32)


## Presence updates may rebuild the rows meanwhile: the strip is looked up when its moment comes.
func _glint_rarest(res: Dictionary) -> void:
	var best := award_set.rarest(_awards_of(res), res.get("placements", []))
	if best.is_empty():
		return
	_glint = create_tween()
	_glint.tween_interval(rarest_delay_sec)
	_glint.tween_callback(func() -> void:
		if int(best[0]) == table_view.own_seat():
			personal_awards.glint(str(best[1]))
			return
		for row in places_box.get_children():
			if int(row.get_meta("seat", -1)) == int(best[0]):
				(row as ResultRow).glint(str(best[1])))


## Seat (as text) → awards; {} for an older server or record.
func _awards_of(res: Dictionary) -> Dictionary:
	var awards: Variant = res.get("awards")
	return awards if awards is Dictionary and res.get("final", false) else {}


func on_event(event_name: String, data: Dictionary) -> void:
	if event_name == "ev.open_contracts":
		content.hide()
	elif event_name == "ev.close_contracts":
		content.show()
		if data.get("play", false):
			_on_again()
		_open_level()


func _on_contract_done() -> void:
	if not _contract_heard:
		_contract_heard = true
		sfx.play(contract_cue)


## Only the own numbers, and only from the final view. They may come some seconds after the result, when
## the server saves them at a second try.
func _render_experience(res: Dictionary) -> void:
	var final: bool = res.get("final", false) and table_view.own_seat() >= 0
	var passed := (Time.get_ticks_msec() - _opened_at) / 1000.0
	var game := str(table_view.data.get("game", ""))
	experience.setup(res.get("progress") if final else null, game, _is_new_experience, xp_delay_sec - passed, _xp_waited)
	if final and res.get("progress") != null and not experience.visible and not _xp_refused:
		_xp_refused = true
		_log.warn("bad_progress", {"game": game})
	if _xp_waited and experience.visible:
		online_events.ev_refresh_profile.emit()
		_log.info("late_experience", {"game": table_view.data.get("game", "")})
	_xp_waited = final and _record == null and not experience.visible


func _on_experience_rested(level: int) -> void:
	if level <= 0 or _record != null:
		return
	_new_level = level
	_level_wait = create_tween()
	_level_wait.tween_interval(rewards_wait_sec)
	_level_wait.tween_callback(_open_level.bind(true))
	_open_level()


## Once, only over this result and nothing else. The rewards are in the profile as soon as it knows the level.
func _open_level(waited: bool = false) -> void:
	if _new_level <= 0 or _leaving or club_card.visible or not content.visible or not is_inside_tree():
		return
	if not waited and profile.level < _new_level and _level_wait.is_running():
		return
	var level := _new_level
	_new_level = 0
	_level_wait.kill()
	reward_show.show_level(level)


func _render_contracts(res: Dictionary) -> void:
	# Nobody hears of contracts before the lesson is done, though the server counts them always.
	var shown: bool = res.get("final", false) and table_view.own_seat() >= 0 and profile.lesson_done
	var passed := (Time.get_ticks_msec() - _opened_at) / 1000.0
	# One thing at a time: the goals move once the experience stands still and the window of a new level is closed.
	contract_strip.held = experience.is_rising() or _new_level > 0 or reward_show.is_open()
	contract_strip.setup(res if shown else {}, _record == null, _is_first_showing, maxf(contracts_delay_sec - passed, experience.time_left()))
	# The late count has just paid: the chips are in the wallet now.
	if _contracts_waited and res.has("contracts"):
		online_events.ev_refresh_profile.emit()
	_contracts_waited = res.has("contracts_pending")


func _is_first_showing() -> bool:
	return _record == null and ContractMarks.new(marks_path).first_time(ContractMarks.PLAYED, profile.user_id, str(table_view.data.get("game", "")))


func _is_new_experience() -> bool:
	return _record == null and ContractMarks.new(marks_path).first_of_recent(ContractMarks.EXPERIENCE, profile.user_id, str(table_view.data.get("game", "")))


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel") and content.visible:
		get_viewport().set_input_as_handled()
		_close()


## Out of the screen: "" = where it was opened from (the list of games, or home after a live table).
func _close(window: String = "") -> void:
	_leaving = true
	if _record != null:
		add_event("ev.close_record", {"window": window})
	else:
		_after_vote(match_events.ev_leave.emit.bind(""))


func deinit() -> void:
	_leaving = true
	# Shutdown can detach the audio player before the registry releases this scene.
	club_card.hide()
	if _arrival != null:
		_arrival.kill()
	if _payout != null:
		_payout.kill()
	if _glint != null:
		_glint.kill()
	if _level_wait != null:
		_level_wait.kill()
	_listener.deinit()
	super.deinit()


func _default_data() -> Dictionary:
	return {"demo": true}


func _render() -> void:
	personal_stats.hide()
	personal_awards.hide()
	var view := table_view
	var res := view.result()
	var placements: Array = res.get("placements", [])
	for child in winner_faces.get_children():
		winner_faces.remove_child(child)
		child.queue_free()
	var mine := view.own_seat()
	var names: PackedStringArray = []
	if not placements.is_empty():
		var featured: Array = [mine] if mine >= 0 else placements[0]
		for seat in featured:
			var avatar := avatar_scene.instantiate() as Avatar
			winner_faces.add_child(avatar)
			var s := view.seat(int(seat))
			avatar.setup(int(s.get("avatar", 0)), str(s.get("name", "")))
			avatar.dimmed = bool(s.get("forfeit", false))
			names.append(_name_of(int(seat)))
		wide.show_people(featured.map(func(seat: Variant) -> Dictionary:
			var s := view.seat(int(seat))
			return {"avatar": s.get("avatar", 0), "left": bool(s.get("forfeit", false))}))
	var place := int(res.get("place", 0))
	var shared: bool = not placements.is_empty() and placements[0].size() > 1
	if place == 1:
		winner_names.text = "Общая победа" if shared else "Победа!"
		winner_sub.text = "Первое место"
	elif mine >= 0:
		winner_names.text = "Вы"
		winner_sub.text = tr("Ваше место · %d") % place if place > 0 else tr("Стол завершён")
	else:
		winner_names.text = "Общая победа" if shared else (names[0] if not names.is_empty() else "Стол завершён")
		winner_sub.text = tr("Ваше место · %d") % place if place > 0 else (tr("Победители стола") if shared else tr("Победитель стола"))
	for child in places_box.get_children():
		places_box.remove_child(child)
		child.queue_free()
	var paid := view.kind() == "public"
	# A record from before 17.12.2026 does not know what the others won.
	var known := paid and res.has("prizes")
	var coins := int(res.get("coins", 0))
	coins_line.visible = paid and coins > 0 and place > 0
	award.text = "+%s" % Cards.chips(coins)
	%CupProgress.hide()
	if paid and view.mode() == "series":
		crown.texture = CupShelf.trophy(view.fee())
		crown.self_modulate = Color.WHITE
		if place > 0:
			var net := coins - view.fee()
			coins_line.visible = true
			award.text = ("+" if net >= 0 else "−") + Cards.chips(absi(net))
			var shot: Variant = res.get("progress")
			if shot is Dictionary and int(shot.get("prestige", 0)) > 0:
				%CupProgress.show()
				%CupProgress.text = tr("+%d престижа") % int(shot.prestige)
			if shot is Dictionary and int(shot.get("rankAfter", 0)) > 0:
				var prior := int(shot.get("rankBefore", 0))
				var rank := int(shot.rankAfter)
				%CupProgress.text += tr("\nСезон #") + (("%d → #" % prior) if prior and prior != rank else "") + str(rank)
	var penalties := {}
	# Tournament standings describe the last deal only. They are not tournament totals.
	if view.mode() == "quick":
		for entry in res.get("standings", []):
			penalties[int(entry["seat"])] = int(entry["minus"])
	var prizes: Dictionary = res.get("prizes", {})
	var awards := _awards_of(res)
	var largest := coins
	for amount in prizes.values():
		largest = maxi(largest, int(amount))
	var prize_width := 144.0 if largest >= 10000 else 112.0
	(headers.get_node("Prize") as Label).custom_minimum_size.x = prize_width
	var can_respect := view.me() >= 0
	headers.get_node("Minus").visible = not penalties.is_empty()
	headers.get_node("Prize").visible = known
	headers.get_node("Respect").visible = can_respect
	var start := 1
	for group in placements:
		for id in group:
			var seat := int(id)
			var own := seat == mine
			var row := line_scene.instantiate() as ResultRow
			places_box.add_child(row)
			row.set_meta("seat", seat)
			var cells := row.get_node("Body/Cells")
			if own:
				row.theme_type_variation = &"NoirResultMe"
				var stats: Variant = res.get("personalStats")
				if stats is Dictionary and res.get("final", false) and view.kind() == "public" and view.mode() == "quick":
					personal_stats.setup(stats)
				cells.get_node("Name").theme_type_variation = &"NoirResultGold"
			cells.get_node("Rank").text = str(start)
			cells.get_node("Rank").visible = start != 1
			cells.get_node("Crown").visible = start == 1
			var info := view.seat(seat)
			var face := cells.get_node("Avatar") as Avatar
			face.setup(int(info.get("avatar", 0)), view.seat_name(seat))
			face.dimmed = bool(info.get("forfeit", false))
			var target := str(info.get("id", ""))
			if not own and not target.is_empty() and target != profile.user_id and not view.is_lesson() and not info.get("bot", false):
				var open_card := face.get_node("OpenCard") as Button
				open_card.visible = true
				open_card.accessibility_name = view.seat_name(seat)
				open_card.pressed.connect(_open_card.bind(seat, target, int(penalties.get(seat, 0))))
			cells.get_node("Name").text = _name_of(seat)
			var minus := cells.get_node("Minus") as Label
			minus.visible = not penalties.is_empty()
			var count := int(penalties.get(seat, 0))
			minus.text = "−%d" % count if count > 0 else ("0" if penalties.has(seat) else "—")
			var prize := cells.get_node("Prize") as Label
			prize.custom_minimum_size.x = prize_width
			prize.visible = known
			var amount := coins if own else int(prizes.get(str(seat), prizes.get(seat, 0)))
			prize.text = "+%s" % Cards.chips(amount) if amount > 0 else "—"
			if paid and view.mode() == "series" and view.fee() > 0:
				var row_net := amount - view.fee()
				prize.text = ("+" if row_net >= 0 else "−") + Cards.chips(absi(row_net))
			if amount > 0:
				prize.theme_type_variation = &"NoirResultGold"
			var earned := AwardSet.paid(awards.get(str(seat)))
			var badges := personal_awards if own else row.awards
			badges.setup(earned, amount if own else -1)
			row.setup(_open_rows.has(seat), _name_of(seat))
			row.ev_toggled.connect(_on_row_toggled.bind(seat))
			row.ev_grown.connect(func() -> void: (wide.scroll if _is_wide else scroll).ensure_control_visible(row))
			cells.get_node("Respect").visible = can_respect
			var button := cells.get_node("Respect/Button") as Button
			button.visible = can_respect and not own
			button.tooltip_text = tr("Уважение · ") + view.seat_name(seat)
			if _respected.has(seat):
				_mark_respected(button)
			button.pressed.connect(_on_respect.bind(seat, button))
		start += (group as Array).size()
	if view.kind() == "friends":
		again_button.text = "Ещё вместе" if _record == null else "Друзья"
	else:
		again_button.text = "Ещё раз"
	_show_rematch()
	_render_experience(res)
	_render_contracts(res)
	_render_moment(res)
	_fit_standings()


## An older server sends no moment: the block simply stays hidden.
func _render_moment(res: Dictionary) -> void:
	var moment: Variant = res.get("moment", null)
	if not (moment is Dictionary) or (moment as Dictionary).get("packet", []).is_empty():
		moment_block.clear()
		return
	var people := {}
	for role in ["author", "checker"]:
		var seat := int(moment.get(role, -1))
		people[role] = {"avatar": int(table_view.seat(seat).get("avatar", 0)), "name": _name_of(seat)}
	moment_block.show_moment(moment, people)


## Keep full-size respect buttons. On short phones spend less height on the winner instead.
func _fit_standings() -> void:
	if _is_wide:
		_fit_wide()
		return
	var content := headers.get_parent() as VBoxContainer
	var count := winner_faces.get_child_count()
	(winner_faces.get_parent() as Control).show()
	var short := frame.size.y < 1320.0
	var dense := places_box.get_child_count() > 4 and frame.size.y < 1500.0
	# The moment scrolls with the places: spend less height on the winner so more of it fits.
	var crowded := moment_block.visible and frame.size.y < 1700.0
	var shared := count > 1
	content.add_theme_constant_override("separation", 4 if short or dense or crowded else 12)
	content.get_node("Title").visible = not dense or (not shared and winner_names.text.length() <= 12)
	var compact: bool = personal_stats.visible or personal_awards.visible or contract_strip.visible
	hero.vertical = shared or not (dense or compact)
	crown.get_parent().visible = (table_view.mode() == "series" and table_view.kind() == "public") or (table_view.own_seat() < 0 or int(table_view.result().get("place", 0)) == 1) and not (dense and shared)
	# Experience that comes late must not move the rows.
	var awaited := _record == null and table_view.own_seat() >= 0
	experience_room.visible = awaited or experience.visible
	experience_room.custom_minimum_size.y = experience.line_height if awaited else 0.0
	(experience_room.get_parent() as BoxContainer).add_theme_constant_override("separation", 0 if dense and experience_room.visible else 8)
	if dense and awaited and not compact:
		content.get_node("Title").hide() # Six rows on a short phone fit whole, with the experience above them.
	# The level sticks out of the portrait: the bar starts clear of it.
	hero.add_theme_constant_override("separation", 24 if experience_room.visible and not hero.vertical else 8)
	var diameter := minf(142.0, 564.0 / maxi(1, count))
	if dense:
		diameter = 72.0 if shared else 120.0
	elif crowded:
		diameter = minf(diameter, 120.0)
	for avatar: Control in winner_faces.get_children():
		avatar.custom_minimum_size = Vector2.ONE * diameter
	# Faces made anew do not always tell their size this far up: the level keeps to this corner.
	var gap := winner_faces.get_theme_constant("separation")
	(winner_faces.get_parent() as Control).custom_minimum_size = Vector2(count * (diameter + gap) - gap, diameter)


## Two columns have room for everything: nothing is hidden or squeezed.
func _fit_wide() -> void:
	_title.show()
	hero.vertical = false
	hero.add_theme_constant_override("separation", 24)
	crown.get_parent().visible = (table_view.mode() == "series" and table_view.kind() == "public") or table_view.own_seat() < 0 or int(table_view.result().get("place", 0)) == 1
	var awaited := _record == null and table_view.own_seat() >= 0
	experience_room.visible = awaited or experience.visible
	experience_room.custom_minimum_size.y = experience.line_height if awaited else 0.0
	(experience_room.get_parent() as BoxContainer).add_theme_constant_override("separation", 8)
	# The face stands on the stage above: only the token of the level is left here.
	var portrait := winner_faces.get_parent() as Control
	portrait.visible = experience_room.visible
	portrait.custom_minimum_size = Vector2.ONE * 72.0
	for row: Control in places_box.get_children():
		row.custom_minimum_size.y = wide.row_height(places_box.get_child_count())


## The result is about my seat even when a bot has finished the game for me.
func _name_of(seat: int) -> String:
	return tr("Вы") if seat == table_view.own_seat() else table_view.seat_name(seat)


func _open_card(seat: int, target: String, minus: int) -> void:
	var info := table_view.seat(seat)
	if _leaving or str(info.get("id", "")) != target:
		return
	_contact = target
	var player := {"cups": info.get("cups", {}), "name": table_view.seat_name(seat), "avatar": info.get("avatar", 0), "minus": minus,
		"title": PlayerProfile.title_name(str(info.get("title", ""))), "level": info.get("level", 0)}
	if info.has("respect"):
		player["respect"] = info["respect"]
	club_card.show_player(player)
	club_card.set_actions(true, false, false)
	club_card.set_relation(_relations.get(target, ClubCard.UNKNOWN), _pending_friends.has(target))
	club_card.open_card()
	if not _pending_friends.has(target):
		_relation_request = Time.get_ticks_usec()
		online_events.ev_load_relation.emit(target, _relation_request)


func _on_relation(target: String, state: String, request: int) -> void:
	if target != _contact or request != _relation_request or state.is_empty() or _pending_friends.has(target):
		return
	_relations[target] = state
	club_card.set_relation(state)


func _request_friend() -> void:
	if _contact.is_empty() or _pending_friends.has(_contact) or club_card.friend_button.disabled:
		return
	_relation_request = -1
	_pending_friends[_contact] = true
	club_card.set_relation(club_card.relation, true)
	online_events.ev_add_friend.emit(_contact)


func _friend_answer(target: String, state: String) -> void:
	if not _pending_friends.erase(target):
		return
	if not state.is_empty():
		_relations[target] = state
	if target == _contact:
		club_card.set_relation(_relations.get(target, ClubCard.UNKNOWN))
		if state.is_empty():
			online_events.ev_toast.emit("Не получилось. Попробуйте ещё раз")


func _on_respect(seat: int, button: Button) -> void:
	if button.disabled or _respected.has(seat) or table_view.me() < 0 or seat == table_view.own_seat():
		return
	_respected.append(seat)
	_mark_respected(button)
	match_events.ev_intent.emit(MatchOps.RESPECT, {"seat": seat})


func _on_row_toggled(open: bool, seat: int) -> void:
	if open:
		_open_rows[seat] = true
	else:
		_open_rows.erase(seat)


func _mark_respected(button: Button) -> void:
	button.theme_type_variation = &"NoirRespectSent"
	button.icon = null
	button.text = "✓"
	button.tooltip_text = "Уважение отправлено"
	button.disabled = true


func _on_again() -> void:
	if again_button.disabled or rematch.mode == RematchBar.Mode.STARTED:
		return
	_leaving = true
	var view := table_view
	_log.info("again", {"kind": view.kind(), "mode": view.mode(), "size": view.size(), "fee": view.fee()})
	if _record != null and view.kind() == "friends":
		_close("friends")
	elif _record != null and view.fee() > 0:
		add_event("ev.close_record", {"window": "tournaments", "fee": view.fee(),
			"size": profile.offered_size(view.mode(), view.size(), view.fee())})
	elif view.kind() == "friends":
		match_events.ev_intent.emit(MatchOps.AGAIN, {})
	elif view.fee() > 0:
		match_events.ev_leave.emit("tournaments")
	else:
		# One search per press: back only if it fails (maybe at once, so it is locked before the request).
		again_button.disabled = true
		rematch.call_button.disabled = true # Not two tables at once.
		_after_vote(online_events.ev_find_table.emit.bind(view.mode(), profile.offered_size(view.mode(), view.size(), 0), 0))


# ------------------------------------------------------------- rematch

## Only the first row of the dock changes; the result, its windows and its sounds know nothing of it.
func _show_rematch() -> void:
	if _record != null or table_view.phase() != "finished":
		return
	var data := table_view.rematch()
	var people := {}
	for seat: Variant in data.get("seats", []):
		people[int(seat)] = table_view.seat(int(seat))
	rematch.show_state(data, people, table_view.own_seat())
	_fit_actions()
	if data.get("missed", false) and not _missed_told:
		_missed_told = true
		online_events.ev_toast.emit("Реванш не собрался")
	if rematch.mode == RematchBar.Mode.STARTED:
		_leaving = true
		club_card.close()
		_way_out = Callable()
	elif not rematch.is_engaged():
		_go_out()


func _fit_actions() -> void:
	var waiting := rematch.mode in [RematchBar.Mode.WAIT, RematchBar.Mode.STARTED]
	again_button.visible = not waiting
	if table_view.kind() == "public":
		again_button.text = "Новый стол" if rematch.visible else "Ещё раз"
	again_button.theme_type_variation = &"NoirLineButton" if rematch.visible else &"NoirGoldButton"


func _on_vote(on: bool) -> void:
	_log.info("rematch_vote", {"on": on})
	match_events.ev_intent.emit(MatchOps.REMATCH, {"game": _game, "on": on, "request": rematch.request_id})


## Every way out takes the own yes back first: the player must not be seated at two tables. The server's word
## decides: when the new game has started already, it is the way.
func _after_vote(go: Callable) -> void:
	if _record != null or not rematch.is_engaged():
		go.call()
		return
	_way_out = go
	rematch.withdraw()


func _go_out() -> void:
	if _way_out.is_valid():
		var go := _way_out
		_way_out = Callable()
		go.call()


func _on_unlocked() -> void:
	_fit_actions()
	if _way_out.is_valid():
		# An unanswered withdrawal cannot authorize another search.
		_way_out = Callable()
		online_events.ev_toast.emit("Нет связи с сервером")
		match_events.ev_leave.emit("")


func _on_error(code: String) -> void:
	if code != "rematch_closed" and not (code == "offline" and rematch.asked != 0):
		return
	if _way_out.is_null():
		online_events.ev_toast.emit(MatchOps.error_text(code) if code == "rematch_closed" else "Нет связи с сервером")
	rematch.clear()
	_on_unlocked()


## The vote is gone with the connection; the fresh view tells how things stand.
func _on_connection(online: bool) -> void:
	if not online:
		rematch.clear()
		_on_unlocked()
