extends IScene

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
@export var winner_faces: Container
@export var winner_names: Label
@export var winner_sub: Label
@export var places_box: VBoxContainer
@export var coins_line: Control
@export var headers: Container
@export var award: Label
@export var again_button: Button
@export var home_button: Button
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
@export var payout_cue: SfxCue
@export var payout_delay_sec: float = 0.95

var _listener := EventListener.new()
var _log: LogChannel
var _respected: Array[int] = []
var _arrival: Tween
var _payout: Tween
var _glint: Tween
var _has_personal_stats := false
## The game from «Игры» on screen, null for the table that has just ended.
var _record: GameRecord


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
		_listener.add(match_events.ev_view, func(_v: Dictionary, _e: Array) -> void: _render())
	date_label.visible = _record != null
	_listener.add(again_button.pressed, _on_again)
	_listener.add(online_events.ev_find_failed, func() -> void: again_button.disabled = false)
	_listener.add(home_button.pressed, _close)
	_listener.add(profile.changed, func() -> void: app_bar.set_balance(profile.balance))
	app_bar.set_balance(profile.balance)
	_listener.add(app_bar.ev_home, _close.bind("home"))
	# No inactive account affordance after a match: return to the lobby first.
	app_bar.account_button.hide()
	_listener.add(frame.resized, _fit_standings)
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
	if won:
		_arrival.tween_property(halo, "modulate:a", 0.82, 0.32)
		_arrival.tween_property(halo, "modulate:a", 0.19, 0.46).set_delay(0.32)
		_arrival.tween_property(crown, "position:y", 0.0, 0.48).from(-22.0).set_trans(Tween.TRANS_CUBIC)


func _play_outcome(place: int, coins: int) -> void:
	if place > 0:
		sfx.play(win_cue if place == 1 else lose_cue)
	if _payout != null:
		_payout.kill()
	if place > 0 and coins > 0 and is_inside_tree():
		_payout = create_tween().set_trans(Tween.TRANS_SINE)
		_payout.tween_interval(payout_delay_sec)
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
		for row in places_box.get_children():
			if int(row.get_meta("seat", -1)) == int(best[0]):
				(row.get_node("Body/Awards") as AwardStrip).glint(str(best[1])))


## Seat (as text) → awards; {} for an older server or record.
func _awards_of(res: Dictionary) -> Dictionary:
	var awards: Variant = res.get("awards")
	return awards if awards is Dictionary and res.get("final", false) else {}


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		_close()


## Out of the screen: "" = where it was opened from (the list of games, or home after a live table).
func _close(window: String = "") -> void:
	if _record != null:
		add_event("ev.close_record", {"window": window})
	else:
		match_events.ev_leave.emit("")


func deinit() -> void:
	if _arrival != null:
		_arrival.kill()
	if _payout != null:
		_payout.kill()
	if _glint != null:
		_glint.kill()
	_listener.deinit()
	super.deinit()


func _default_data() -> Dictionary:
	return {"demo": true}


func _render() -> void:
	_has_personal_stats = false
	var view := table_view
	var res := view.result()
	var placements: Array = res.get("placements", [])
	for child in winner_faces.get_children():
		winner_faces.remove_child(child)
		child.queue_free()
	var names: PackedStringArray = []
	if not placements.is_empty():
		for seat in placements[0]:
			var avatar := avatar_scene.instantiate() as Avatar
			winner_faces.add_child(avatar)
			var s := view.seat(int(seat))
			avatar.setup(int(s.get("avatar", 0)), str(s.get("name", "")))
			names.append(_name_of(int(seat)))
	var place := int(res.get("place", 0))
	var shared := names.size() > 1
	if place == 1:
		winner_names.text = "Общая победа" if shared else "Победа!"
		winner_sub.text = "Вы разделили первое место" if shared else "Первое место"
	else:
		winner_names.text = "Общая победа" if shared else (names[0] if not names.is_empty() else "Стол завершён")
		winner_sub.text = "Ваше место · %d" % place if place > 0 else ("Победители стола" if shared else "Победитель стола")
	for child in places_box.get_children():
		places_box.remove_child(child)
		child.queue_free()
	var mine := view.own_seat()
	var paid := view.kind() == "public"
	# A record from before 17.12.2026 does not know what the others won.
	var known := paid and res.has("prizes")
	var coins := int(res.get("coins", 0))
	coins_line.visible = paid and coins > 0 and place > 0
	award.text = "+%s" % Cards.chips(coins)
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
			var row := line_scene.instantiate() as PanelContainer
			places_box.add_child(row)
			row.set_meta("seat", seat)
			var cells := row.get_node("Body/Cells")
			if own:
				row.theme_type_variation = &"NoirResultMe"
				var stats: Variant = res.get("personalStats")
				if stats is Dictionary and res.get("final", false) and view.kind() == "public" and view.mode() == "quick":
					var strip := row.get_node("Body/PersonalStats")
					strip.setup(stats)
					_has_personal_stats = strip.visible
				cells.get_node("Name").theme_type_variation = &"NoirResultGold"
			cells.get_node("Rank").text = str(start)
			var info := view.seat(seat)
			var face := cells.get_node("Avatar") as Avatar
			face.setup(int(info.get("avatar", 0)), view.seat_name(seat))
			face.dimmed = bool(info.get("forfeit", false))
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
			if amount > 0:
				prize.theme_type_variation = &"NoirResultGold"
			var earned := AwardSet.paid(awards.get(str(seat)))
			(row.get_node("Body/Awards") as AwardStrip).setup(earned, amount if own else -1)
			cells.get_node("Respect").visible = can_respect
			var button := cells.get_node("Respect/Button") as Button
			button.visible = can_respect and not own
			button.tooltip_text = "Уважение · " + view.seat_name(seat)
			if _respected.has(seat):
				_mark_respected(button)
			button.pressed.connect(_on_respect.bind(seat, button))
		start += (group as Array).size()
	if view.kind() == "friends":
		again_button.text = "В комнату" if _record == null else "Друзья"
	else:
		again_button.text = "Ещё раз"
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
	var content := headers.get_parent() as VBoxContainer
	var hero := winner_faces.get_parent() as BoxContainer
	var count := winner_faces.get_child_count()
	var short := frame.size.y < 1320.0
	var dense := places_box.get_child_count() > 4 and frame.size.y < 1500.0
	# The moment scrolls with the places: spend less height on the winner so more of it fits.
	var crowded := moment_block.visible and frame.size.y < 1700.0
	var shared := count > 1
	content.add_theme_constant_override("separation", 4 if short or dense or crowded else 12)
	content.get_node("Title").visible = not dense or (not shared and winner_names.text.length() <= 12)
	var compact := _has_personal_stats and (crowded or short)
	hero.vertical = shared or not (dense or compact)
	crown.get_parent().visible = not (dense and shared)
	var diameter := minf(142.0, 564.0 / maxi(1, count))
	if dense:
		diameter = 72.0 if shared else 120.0
	elif crowded:
		diameter = minf(diameter, 120.0)
	for avatar: Control in winner_faces.get_children():
		avatar.custom_minimum_size = Vector2.ONE * diameter


## The result is about my seat even when a bot has finished the game for me.
func _name_of(seat: int) -> String:
	return "Вы" if seat == table_view.own_seat() else table_view.seat_name(seat)


func _on_respect(seat: int, button: Button) -> void:
	if button.disabled or _respected.has(seat) or table_view.me() < 0 or seat == table_view.own_seat():
		return
	_respected.append(seat)
	_mark_respected(button)
	match_events.ev_intent.emit(MatchOps.RESPECT, {"seat": seat})


func _mark_respected(button: Button) -> void:
	button.theme_type_variation = &"NoirRespectSent"
	button.icon = null
	button.text = "✓"
	button.tooltip_text = "Уважение отправлено"
	button.disabled = true


func _on_again() -> void:
	if again_button.disabled:
		return
	var view := table_view
	_log.info("again", {"kind": view.kind(), "mode": view.mode(), "size": view.size(), "fee": view.fee()})
	if _record != null and view.kind() == "friends":
		_close("friends")
	elif _record != null and view.fee() > 0:
		add_event("ev.close_record", {"window": "tournaments", "fee": view.fee(), "size": view.size()})
	elif view.kind() == "friends":
		match_events.ev_intent.emit(MatchOps.AGAIN, {})
	elif view.fee() > 0:
		match_events.ev_leave.emit("tournaments")
	else:
		# One search per press: back only if it fails (maybe at once, so it is locked before the request).
		again_button.disabled = true
		online_events.ev_find_table.emit(view.mode(), view.size(), 0)
