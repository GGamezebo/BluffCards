extends IScene

## Game table (concept/design «Игровой стол», «Новый круг», «Перевод», «Выбор карты», «Вскрытие»,
## «Добор и четвёрки», «Итог раздачи», «Наблюдение», «Вылет», «Реакции», «Карточка соперника»,
## «Переподключение», «Игрок отошёл», «Выход из партии»). Pure view of the server's table view
## plus local choices (selected cards, claim, picking a card). Moves go out as MatchEvents intents.
## Server events play as flights first; the new view replaces the old one when they land.

@export var table_view: TableView
@export var match_events: MatchEvents
@export var online_events: OnlineEvents
@export var reaction_set: ReactionSet
@export var log_settings: LogSettings
## Shown when the scene runs alone (F6).
@export var demo_view: TableView

@export_group("Layout")
@export var title_label: Label
@export var deal_label: Label
@export var menu_button: Button
@export var rank_strip: RankRow
@export var felt_area: Control
@export var felt: Control
@export var seats_layer: Control
@export var deck_label: Label
@export var deck_stack: CardStack
@export var trick: TrickView
@export var instruction_panel: Control
@export var instruction_label: Label
@export var motion_status: Label
## First-time hints: each one once per device, so a newcomer learns the game while playing.
@export var hint_panel: TableHint
@export var hint_texts: TableHintTexts
## Ids of the hints already shown (not used when the scene runs alone: F6 shows every hint).
@export var hints_path: String = "user://seen_hints.cfg"
@export var hand_head_label: Label
@export var own_minus_badge: Control
@export var own_avatar: Avatar
@export var turn_label: Label
@export var reactions_button: Button
@export var hand: HandView
@export var picker: RankRow
@export var check_button: Button
@export var transfer_button: Button
@export var declare_button: Button
@export var back_button: Button
@export var side_left: Control
@export var side_right: Control
@export var history_side: VBoxContainer
@export var quick_side: VBoxContainer
@export var motion: TableMotion
@export var four_burst: FourBurst
@export var table_news: TableNews
@export var reactions_sheet: ReactionsSheet

@export_group("Dialogs")
@export var menu_dialog: ModalDialog
@export var menu_history: Button
@export var menu_reactions: Button
@export var menu_leave: Button
@export var history_dialog: ModalDialog
@export var history_list: VBoxContainer
@export var rank_dialog: ModalDialog
@export var player_dialog: ModalDialog
@export var player_avatar: Avatar
@export var player_cards: ListLine
@export var player_minus: ListLine
@export var player_respect: ListLine
@export var mute_button: Button
@export var friend_button: Button
@export var report_button: Button
@export var block_button: Button
@export var report_dialog: ModalDialog
@export var report_reasons: Container
@export var leave_dialog: ModalDialog
@export var away_dialog: ModalDialog
@export var offline_dialog: ModalDialog
@export var watch_dialog: ModalDialog
@export var round_dialog: ModalDialog
@export var round_list: VBoxContainer
@export var lesson_dialog: ModalDialog

@export_group("Templates")
@export var seat_scene: PackedScene
@export var line_scene: PackedScene
@export var note_scene: PackedScene

@export_group("Tuning")
## Opponent places on the felt by their count (fractions of the felt; concept/design club.js).
@export var seat_positions: Dictionary = {
	1: [Vector2(0.5, 0.11)],
	2: [Vector2(0.17, 0.22), Vector2(0.83, 0.22)],
	3: [Vector2(0.13, 0.34), Vector2(0.5, 0.1), Vector2(0.87, 0.34)],
	4: [Vector2(0.13, 0.4), Vector2(0.32, 0.11), Vector2(0.68, 0.11), Vector2(0.87, 0.4)],
	5: [Vector2(0.12, 0.52), Vector2(0.2, 0.19), Vector2(0.5, 0.09), Vector2(0.8, 0.19), Vector2(0.88, 0.52)],
	6: [Vector2(0.11, 0.62), Vector2(0.12, 0.33), Vector2(0.32, 0.1), Vector2(0.68, 0.1), Vector2(0.88, 0.33), Vector2(0.89, 0.62)],
	7: [Vector2(0.11, 0.73), Vector2(0.1, 0.45), Vector2(0.19, 0.2), Vector2(0.5, 0.09), Vector2(0.81, 0.2), Vector2(0.9, 0.45), Vector2(0.89, 0.73)],
	8: [Vector2(0.12, 0.78), Vector2(0.1, 0.5), Vector2(0.14, 0.23), Vector2(0.35, 0.09), Vector2(0.65, 0.09), Vector2(0.86, 0.23), Vector2(0.9, 0.5), Vector2(0.88, 0.78)],
	9: [Vector2(0.12, 0.79), Vector2(0.1, 0.55), Vector2(0.11, 0.3), Vector2(0.27, 0.11), Vector2(0.5, 0.08), Vector2(0.73, 0.11), Vector2(0.89, 0.3), Vector2(0.9, 0.55), Vector2(0.88, 0.79)],
}
## Seats from this count get the small faces.
@export var dense_from: int = 6
## A pile at least this big shakes the felt when taken.
@export var big_pile: int = 10
@export var own_reaction_sec: float = 2.0
## «Последние карты!»: a hand emptied into the packet, the next player must check.
@export var last_cards_color: Color = Color("#d8432f")
## «Без карт!»: a player leaves the deal with an empty hand and an empty deck.
@export var out_color: Color = Color("#2f9e55")
## «Блеф!»: the opened card is not the claimed rank, the player who claimed it takes the pile.
@export var bluff_color: Color = Color("#d8432f")
## «Правда!»: the opened card is the claimed rank, the checker takes the pile.
@export var truth_color: Color = Color("#2f9e55")
## Checks come every round: their stamp holds shorter than the rare news.
@export var verdict_hold_sec: float = 0.7
## Match content stays at this scene-space Y across phases and hand sizes.
@export var match_top: float = 300.0
## Keep the selectable packet near screen center, reserving space for the hand.
@export_range(0.35, 0.55) var packet_center_ratio: float = 0.48
@export var hand_reserve_height: float = 420.0

var _listener := EventListener.new()
var _log: LogChannel
var _view := TableView.new()
var _queue: Array = []
var _busy: bool = false
var _hand_replay_busy: bool = false
var _away: bool = false
var _return_pending: bool = false
var _move_pending: bool = false
var _selected: Array[int] = []
var _claim: int = -1
var _checking: bool = false
var _turn_key: String = ""
var _selection_round: String = ""
var _turn_left: float = 0.0
var _turn_total: float = 0.0
var _seat_nodes: Dictionary = {}
var _muted: Array[String] = []
var _sent: Array[float] = []
var _player_seat: int = -1
var _watch_seen_deal: int = -1
var _round_ready_sent: int = -1
var _next_left: float = 0.0
var _lesson_shown: bool = false
var _eliminated_shown: bool = false
var _own_reaction_until: float = 0.0
## Event replay: what the table shows while cards are in the air (the view lands afterwards).
var _shown_hand: Array[int] = []
var _shown_cards: int = 0
var _shown_minus: int = 0
var _shown_deck: int = 0
var _shown_dead: Dictionary = {}
var _in_air: Array[Tween] = []
var _hints: TableHints


func initialize(data: Dictionary) -> void:
	_log = LogChannel.new("table", log_settings)
	if hint_texts.enabled:
		_hints = TableHints.new("" if data.get("demo", false) else hints_path)
	_listener.add(hint_panel.ev_dismissed, func(_id: String) -> void: _update_hint())
	if data.get("demo", false):
		table_view.set_view(demo_view.data.duplicate(true))
	_listener.add(match_events.ev_view, _on_view)
	_listener.add(match_events.ev_reaction, _on_reaction)
	_listener.add(match_events.ev_error, _on_error)
	_listener.add(match_events.ev_connection, _on_connection)
	_listener.add(menu_button.pressed, func() -> void: menu_dialog.open_dialog("Меню стола"))
	_listener.add(menu_history.pressed, _open_history)
	_listener.add(menu_reactions.pressed, _open_reactions)
	_listener.add(menu_leave.pressed, _open_leave)
	_listener.add(reactions_button.pressed, _open_reactions)
	_listener.add(rank_strip.ev_rank_pressed, _open_rank_info)
	_listener.add(picker.ev_rank_pressed, func(rank: int) -> void:
		_claim = rank
		_render()
	)
	_listener.add(hand.ev_selection_changed, func(sel: Array) -> void:
		_selected.assign(sel)
		_render_controls()
	)
	_listener.add(trick.ev_pick, _on_pick)
	_listener.add(check_button.pressed, _on_check_pressed)
	_listener.add(transfer_button.pressed, _submit_play)
	_listener.add(declare_button.pressed, _submit_play)
	_listener.add(back_button.pressed, func() -> void:
		_checking = false
		_render()
	)
	_listener.add(reactions_sheet.ev_react, _send_reaction)
	_listener.add(mute_button.pressed, _toggle_mute)
	_listener.add(friend_button.pressed, _add_friend)
	_listener.add(report_button.pressed, func() -> void:
		player_dialog.close()
		report_dialog.open_dialog("Пожаловаться", "Почему?", "", "Отмена")
	)
	_listener.add(report_dialog.ev_secondary, report_dialog.close)
	_listener.add(block_button.pressed, _block_player)
	_listener.add(leave_dialog.ev_primary, leave_dialog.close)
	_listener.add(leave_dialog.ev_secondary, _leave_table)
	_listener.add(away_dialog.ev_primary, _return_to_table)
	_listener.add(watch_dialog.ev_primary, watch_dialog.close)
	_listener.add(watch_dialog.ev_secondary, func() -> void: match_events.ev_leave.emit(""))
	_listener.add(round_dialog.ev_primary, _on_round_primary)
	_listener.add(round_dialog.ev_secondary, func() -> void: match_events.ev_leave.emit(""))
	_listener.add(lesson_dialog.ev_primary, func() -> void: match_events.ev_leave.emit(""))
	for child in quick_side.get_children():
		var quick := child as Button
		if quick != null:
			_listener.add(quick.pressed, _send_reaction.bind("phrase", reaction_set.phrases.find(quick.text), -1))
	for child in report_reasons.get_children():
		var reason := child as Button
		if reason != null:
			_listener.add(reason.pressed, _report.bind(reason.text))
	_listener.add(felt_area.resized, _place_seats)
	_listener.add(felt_area.get_parent().resized, func() -> void: _place_seats.call_deferred())
	_listener.add(side_left.visibility_changed, _update_wide)
	_update_wide()
	_sync_presence(table_view.data)
	_apply(table_view.data, [])
	if not table_view.entrance_events.is_empty():
		var entrance := table_view.entrance_events.duplicate(true)
		table_view.entrance_events.clear()
		_deal_entrance(entrance)
	_log.info("open", {"kind": _view.kind(), "mode": _view.mode(), "seats": _view.seats().size()})


func _deal_entrance(events: Array) -> void:
	_busy = true
	_render_controls()
	motion_status.text = "Тасуем и раздаём карты"
	# The dealt view is already on screen: rewind to an empty table, shuffle, deal it out.
	_begin_replay(events, table_view.data)
	await deck_stack.shuffle()
	if not is_inside_tree():
		return
	await _animate(events)
	if not is_inside_tree():
		return
	_busy = false
	_render()
	_pump()


func deinit() -> void:
	_listener.deinit()
	_queue.clear()
	super.deinit()


func _exit_tree() -> void:
	# During application shutdown tree exit precedes the HFSM registry's deinit.
	_listener.deinit()


func _default_data() -> Dictionary:
	return {"demo": true}

func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		for child in get_children():
			if child is ModalDialog and child.visible:
				get_viewport().set_input_as_handled()
				return
		menu_dialog.open_dialog("Меню стола")
		get_viewport().set_input_as_handled()


func _process(delta: float) -> void:
	if _turn_total > 0.0:
		_turn_left = maxf(0.0, _turn_left - delta)
		_update_timer()
	if _next_left > 0.0:
		_next_left = maxf(0.0, _next_left - delta)
		if round_dialog.visible:
			round_dialog.title_label.text = _round_title()
	if _own_reaction_until > 0.0 and Time.get_ticks_msec() / 1000.0 > _own_reaction_until:
		_own_reaction_until = 0.0
		if not _busy:
			_render_controls()


# ------------------------------------------------------------------ server updates

func _on_view(view: Dictionary, events: Array) -> void:
	# Presence confirmations must not wait behind card animations.
	_sync_presence(view)
	_queue.append({"view": view, "events": events})
	_pump()


func _sync_presence(view: Dictionary) -> void:
	var latest := TableView.new()
	latest.set_view(view)
	_away = latest.phase() == "playing" and bool(latest.seat(latest.me()).get("away", false))
	if not _away:
		_return_pending = false
		away_dialog.hide()


func _return_to_table() -> void:
	_return_pending = true
	away_dialog.hide()
	match_events.ev_intent.emit(MatchOps.BACK, {})


func _pump() -> void:
	if _busy:
		return
	while not _queue.is_empty():
		var item: Dictionary = _queue.pop_front()
		var events: Array = item["events"]
		if not _view.is_empty() and _has_motion(events):
			_busy = true
			_begin_replay(events, item["view"])
			_render_controls()
			await _animate(events)
			_busy = false
			if not is_inside_tree():
				return
		_apply(item["view"], events)


func _has_motion(events: Array) -> bool:
	for e in events:
		if str(e.get("t", "")) in ["play", "reveal", "collect", "draw", "four", "out", "turn"]:
			return true
	return false


func _apply(view: Dictionary, _events: Array) -> void:
	_move_pending = false
	_view.set_view(view)
	var d := _view.deal()
	var selection_round := "%d:%d" % [int(view.get("deal_no", 0)), int(d.get("round", 0))]
	if selection_round != _selection_round:
		_selection_round = selection_round
		_selected.clear()
	else:
		_selected = _selected.filter(func(card: int) -> bool: return _view.hand().has(card))
	var key := "%d:%d:%s:%d:%d" % [int(view.get("deal_no", 0)), int(d.get("round", 0)), str(d.get("phase", "")), int(d.get("actor", -1)), int(d.get("packet", 0))]
	if key != _turn_key:
		_turn_key = key
		_claim = -1
		_checking = false
	# BACK can restart the same player's timer without changing the turn key.
	_turn_total = float(d.get("turn_total", 0))
	_turn_left = float(d.get("turn_left", 0))
	_render()


# ------------------------------------------------------------------ render

func _render() -> void:
	var v := _view
	# While cards fly the replay owns the visuals; the view lands when they do.
	if v.is_empty() or _busy:
		return
	var d := v.deal()
	var dphase := v.deal_phase()
	var deal_no := int(v.data.get("deal_no", 0))
	title_label.text = "%s · %d мест" % [v.title(), v.seats().size()]
	deal_label.text = "Миссия" if v.kind() == "lesson" else ("Раздача %d" % deal_no if v.mode() == "series" else "")
	var claim := int(d.get("claim", -1)) if dphase == "reply" or dphase == "reveal" else -1
	rank_strip.set_state(v.dead_ranks(), claim)
	_show_deck(int(d.get("deck", 0)))
	_render_seats()
	trick.render(v, _can_check())
	var me := v.seat(v.me())
	own_minus_badge.visible = v.me() >= 0
	own_minus_badge.count = (me.get("minus", []) as Array).size()
	own_avatar.visible = v.me() >= 0
	own_avatar.setup(int(me.get("avatar", 0)), str(me.get("name", "")))
	own_avatar.ring = v.is_my_turn() and v.phase() == "playing"
	if v.me() < 0:
		hand_head_label.text = "Вы наблюдаете"
	elif not bool(me.get("alive", true)):
		hand_head_label.text = "Вы выбыли · наблюдаете"
	else:
		_show_own_counts(v.hand().size(), (me.get("minus", []) as Array).size())
	hand.setup(v.hand(), _can_preselect(), _selected)
	_render_controls()
	_render_side()
	_render_overlays()


func _render_seats() -> void:
	var v := _view
	var d := v.deal()
	var dphase := v.deal_phase()
	var order := _opponents()
	var dense := order.size() >= dense_from
	var wanted := {}
	for s in order:
		wanted[int(s["seat"])] = true
	for seat in _seat_nodes.keys():
		if not wanted.has(seat):
			(_seat_nodes[seat] as Node).queue_free()
			_seat_nodes.erase(seat)
	for s in order:
		var seat := int(s["seat"])
		var node: TableSeat = _seat_nodes.get(seat)
		if node == null:
			node = seat_scene.instantiate() as TableSeat
			seats_layer.add_child(node)
			node.ev_seat_pressed.connect(_open_player)
			_seat_nodes[seat] = node
		var acting := (dphase == "open" or dphase == "reply") and int(d.get("actor", -1)) == seat
		var target := dphase == "reply" and int(d.get("last", -1)) == seat
		var ratio := _turn_left / _turn_total if acting and _turn_total > 0.0 else -1.0
		node.setup(s, str(s.get("name", "")), acting, target, ratio, dense)
	_place_seats()


func _place_seats() -> void:
	var order := _opponents()
	var area := seats_layer.size
	var rows := ceili(float(order.size()) / 5.0)
	var center := trick.get_parent() as Control
	# Reserved seat rail + match stage. Neither hand size nor phase changes these slots.
	var rail_height := 160.0 if rows <= 1 else 280.0
	var frame := felt_area.get_parent() as Control
	var target_y := get_viewport().get_visible_rect().size.y * packet_center_ratio
	var base_y := felt_area.global_position.y + rail_height + 187.0
	var bottom := minf(frame.get_global_rect().end.y, get_viewport().get_visible_rect().size.y - 24.0)
	var room := bottom - felt_area.global_position.y - rail_height - 436.0 - hand_reserve_height
	var shift := clampf(target_y - base_y, 0.0, maxf(0.0, room))
	center.offset_top = rail_height + shift
	center.offset_bottom = rail_height + shift + 436.0
	felt_area.custom_minimum_size.y = rail_height + shift + 436.0
	for i in order.size():
		var node: TableSeat = _seat_nodes.get(int(order[i]["seat"]))
		if node == null:
			continue
		node.size = Vector2(128, 146 if rows <= 1 else 130)
		var row := floori(float(i) / 5.0)
		var count_in_row := mini(5, order.size() - row * 5)
		var along := (float(i % 5) + 0.5) / count_in_row
		var base := maxf(4.0, shift - 64.0)
		var room_for_arc := rail_height + shift - 22.0 - (base + (rows - 1) * 128.0 + node.size.y)
		var arc := minf(48.0, maxf(0.0, room_for_arc))
		var arc_position := float(i % 5) / maxf(1.0, count_in_row - 1) if count_in_row > 1 else 0.5
		var bend := pow((arc_position - 0.5) * 2.0, 2.0) * arc
		node.position = Vector2(along * area.x - node.size.x * 0.5, base + row * 128.0 + bend)


## Opponents clockwise, starting with the player after me.
func _opponents() -> Array:
	var seats := _view.seats()
	var me := _view.me()
	var out: Array = []
	for k in seats.size():
		var i := (me + 1 + k) % seats.size() if me >= 0 else k
		if i != me:
			out.append(seats[i])
	return out


func _my_turn() -> bool:
	return _view.is_my_turn() and not _busy and not _away and not _return_pending and not _move_pending


func _can_check() -> bool:
	return _my_turn() and _view.deal_phase() == "reply"


func _can_preselect() -> bool:
	if (_busy and _hand_replay_busy) or _away or _return_pending or _move_pending or _view.kind() == "lesson":
		return false
	if _view.me() < 0 or _view.phase() != "playing":
		return false
	return bool(_view.seat(_view.me()).get("alive", true)) and _view.deal_phase() in ["open", "reply"]


func _can_select() -> bool:
	if not _my_turn() or _view.kind() == "lesson":
		return false
	var d := _view.deal()
	return _view.deal_phase() == "open" or (_view.deal_phase() == "reply" and not bool(d.get("mandatory", false)))


func _render_controls() -> void:
	var v := _view
	var d := v.deal()
	var dphase := v.deal_phase()
	var mine := _my_turn()
	var mandatory := bool(d.get("mandatory", false))
	var lesson := v.kind() == "lesson"
	var opening := v.is_my_turn() and dphase == "open"
	var replying := v.is_my_turn() and dphase == "reply"
	hand.set_selectable(_can_preselect())
	picker.visible = opening and not lesson
	picker.set_state(v.dead_ranks(), _claim)
	declare_button.visible = opening
	declare_button.text = _action_text("Объявить", _claim)
	declare_button.disabled = not mine or _selected.is_empty() or _claim < 0
	check_button.visible = false
	check_button.disabled = not mine
	transfer_button.visible = mine and replying and not mandatory and not lesson
	transfer_button.text = _action_text("Перевести", int(d.get("claim", -1)))
	transfer_button.disabled = not _can_select() or _selected.is_empty()
	back_button.visible = false
	instruction_label.text = _instruction(opening, replying and mine, mandatory or lesson)
	_update_hint()
	instruction_panel.visible = true
	if _busy:
		turn_label.text = ""
	elif dphase == "done" or v.phase() == "interlude":
		turn_label.text = "Раздача окончена"
	elif dphase == "reveal":
		turn_label.text = "Вскрытие"
	elif v.is_my_turn():
		turn_label.text = "Ваш ход"
	else:
		turn_label.text = "Ход · %s" % v.seat_name(v.actor())
	_update_timer()
	# The opening picker occupies the packet slot; the action rail never changes height.
	picker.visible = opening and not lesson
	trick.backs.get_parent().visible = not picker.visible


## «Объявить: две дамы» — the button says what goes on the table; just the verb until cards
## (and, when opening, a rank) are chosen.
func _action_text(verb: String, rank: int) -> String:
	if _selected.is_empty() or rank < 0:
		return verb
	return "%s: %s" % [verb, Cards.claim_text(rank, _selected.size()).to_lower()]


## One line over the packet: what to do now, in the words of the table.
func _instruction(opening: bool, replying: bool, check_only: bool) -> String:
	var v := _view
	var dphase := v.deal_phase()
	if opening:
		if _selected.is_empty():
			return "Ваш ход: выберите любые карты в руке"
		return "Назовите номинал — можно соврать" if _claim < 0 else "Готово — объявите ход"
	if replying:
		if check_only:
			return "Проверьте: нажмите на любую карту"
		if _selected.is_empty():
			return "Не верите — нажмите на карту. Верите — переводите"
		return "Переведите выбранные карты как %s" % Cards.plural_nominative(int(v.deal().get("claim", -1)))
	if dphase == "reveal":
		return "Проверка · стопку забирает проигравший"
	if dphase == "reply":
		return "%s решает: верить или проверить" % v.seat_name(v.actor())
	if dphase == "open":
		return "%s начинает новый круг" % v.seat_name(v.actor())
	return ""


## First-time hint for the current turn; an unanswered hint stays until «Понятно».
func _update_hint() -> void:
	if _busy or _hints == null:
		return
	var shown := hint_panel.hint_id
	if shown in ["open", "reply", "mandatory"] and not _view.is_my_turn():
		hint_panel.hide_hint()
		shown = ""
	if not shown.is_empty():
		return
	_show_hint(_hints.for_view(_view))


## Hint after a table event (check, four, last cards) the first time the player sees it.
func _offer_hint(id: String) -> void:
	if _hints == null or _hints.is_seen(id) or _view.kind() == "lesson" or _view.me() < 0:
		return
	_show_hint(id)


func _show_hint(id: String) -> void:
	if id.is_empty():
		return
	hint_panel.show_hint(id, hint_texts.text(id, TableHints.values(_view)))
	_hints.mark_seen(id)
	_log.info("hint", {"id": id})


func _update_timer() -> void:
	if _turn_total <= 0.0 or _busy or _view.deal_phase() not in ["open", "reply"]:
		return
	var seconds := int(ceilf(minf(_turn_left, _turn_total)))
	var base := "Ваш ход" if _view.is_my_turn() else "Ход · %s" % _view.seat_name(_view.actor())
	turn_label.text = "%s · %d с" % [base, seconds]
	var node: TableSeat = _seat_nodes.get(_view.actor())
	if node != null:
		node.set_turn_ratio(_turn_left / _turn_total)


func _render_side() -> void:
	if not side_left.visible:
		return
	for child in history_side.get_children():
		child.queue_free()
	var lines := _history_lines()
	for i in range(maxi(0, lines.size() - 14), lines.size()):
		var note := note_scene.instantiate() as Label
		history_side.add_child(note)
		note.text = lines[i]


func _render_overlays() -> void:
	var v := _view
	var me := v.seat(v.me())
	var deal_no := int(v.data.get("deal_no", 0))
	var away := _away and not _return_pending and v.phase() == "playing"
	if away and not away_dialog.visible:
		away_dialog.open_dialog("Вы отошли", "Два хода подряд пропущены. За вас играет бот, пока вы не вернётесь.", "Я тут")
	elif not away and away_dialog.visible:
		away_dialog.hide()
	if v.phase() == "playing" and bool(me.get("out", false)) and v.deal_phase() != "done" and _watch_seen_deal != deal_no:
		_watch_seen_deal = deal_no
		watch_dialog.open_dialog("Вы вышли из раздачи", "Колода и рука пусты. Ваши минусы: −%d. Дождитесь конца раздачи." % (me.get("minus", []) as Array).size(), "Наблюдать за столом")
	if v.me() >= 0 and v.mode() == "series" and not bool(me.get("alive", true)) and not _eliminated_shown and v.phase() == "playing":
		_eliminated_shown = true
		var rest: PackedStringArray = []
		for s in v.seats():
			if bool(s.get("alive", true)):
				rest.append(str(s.get("name", "")))
		watch_dialog.open_dialog("Вы выбыли", "У вас больше всего минусов. Продолжают: %s." % ", ".join(rest), "Наблюдать за столом", "На главную")
	if v.phase() == "interlude":
		_open_round()
	elif round_dialog.visible:
		round_dialog.hide()
	if v.kind() == "lesson" and v.phase() == "finished" and not _lesson_shown:
		_lesson_shown = true
		var truth := false
		for e in v.data.get("history", []):
			if str(e.get("t", "")) == "reveal":
				truth = bool(e.get("truth", false))
		lesson_dialog.open_dialog("Миссия пройдена",
			("Это была правда — стопку забирает проверявший." if truth else "Маша блефовала — стопку забирает она.")
			+ "\nПроверяется ровно одна карта. Ошибся — забираешь всю стопку.", "В клуб")


# ------------------------------------------------------------------ moves

func _on_check_pressed() -> void:
	if not _can_check():
		return
	_checking = true
	_selected.clear()
	_render()


func _on_pick(index: int) -> void:
	if not _can_check():
		return
	_log.info("check", {"pick": index})
	_checking = false
	_move_pending = true
	match_events.ev_intent.emit(MatchOps.CHECK, {"index": index})
	_render_controls()


func _submit_play() -> void:
	if not _can_select() or _selected.is_empty():
		return
	var opening := _view.deal_phase() == "open"
	if opening and _claim < 0:
		return
	var rank := _claim if opening else int(_view.deal().get("claim", -1))
	_log.info("play", {"open": opening, "count": _selected.size()})
	_move_pending = true
	match_events.ev_intent.emit(MatchOps.PLAY, {"cards": _selected.duplicate(), "rank": rank})
	_selected.clear()
	_claim = -1
	_render_controls()


# ------------------------------------------------------------------ animations

## Replay starts from what the screen shows now; the deck holds the cards still to be dealt.
func _begin_replay(events: Array, view: Dictionary) -> void:
	_hand_replay_busy = false
	for event in events:
		var kind := str(event.get("t", ""))
		if kind == "deal" or (int(event.get("seat", -1)) == _view.me() and kind in ["play", "collect", "draw", "four", "out"]):
			_hand_replay_busy = true
	_shown_hand = _view.hand()
	_shown_cards = _shown_hand.size()
	_shown_minus = (_view.seat(_view.me()).get("minus", []) as Array).size()
	_shown_dead = _view.dead_ranks()
	var drawn := 0
	var new_deal := false
	for e in events:
		match str(e.get("t", "")):
			"draw":
				drawn += int(e.get("count", 0))
			"deal":
				new_deal = true
	var deal: Variant = view.get("deal", null)
	var deck := int((deal as Dictionary).get("deck", 0)) if deal is Dictionary else int(_view.deal().get("deck", 0))
	_show_deck(deck + drawn)
	if new_deal:
		_clear_for_deal()


## A new deal starts from empty hands, no minuses and no collected ranks.
func _clear_for_deal() -> void:
	_shown_hand.clear()
	_shown_cards = 0
	_shown_minus = 0
	_shown_dead = {}
	hand.show_incoming([], [])
	_show_own_counts(0, 0)
	for node in _seat_nodes.values():
		(node as TableSeat).show_counts(0, 0)
	rank_strip.set_state({}, -1)


func _animate(events: Array) -> void:
	for index in events.size():
		var e: Dictionary = events[index]
		if not is_inside_tree():
			return
		var t := str(e.get("t", ""))
		var seat := int(e.get("seat", -1))
		var count := int(e.get("count", 0))
		_log.debug("motion", {"t": t, "seat": seat, "count": count})
		# Deal flights overlap one another; anything else waits for the cards to land.
		if t != "draw":
			await _land_all()
			if not is_inside_tree():
				return
		match t:
			"play":
				await _animate_play(e, seat, count)
				if _hand_emptied(seat):
					await _animate_last_cards(seat, _next_turn(events, index))
			"reveal":
				motion_status.text = "%s · проверка одной карты" % _view.seat_name(seat)
				await motion.fly(_place_of(seat), trick.center_global(), "?", t)
				await _animate_verdict(e)
			"collect":
				await _animate_collect(e, seat, count)
			"draw":
				await _animate_draw(e, seat, count)
			"four":
				await _animate_four(e, seat)
			"out":
				await _animate_out(seat)
			"turn":
				var to := int(e.get("to", -1))
				motion_status.text = "Ваш ход" if to == _view.me() else "Ходит %s" % _view.seat_name(to)
				var from := trick.center_global() if seat < 0 else _place_of(seat)
				await motion.fly(from, _place_of(to), "•", t)
	await _land_all()
	motion_status.text = ""


func _land_all() -> void:
	for tween in _in_air:
		if tween != null and tween.is_valid() and tween.is_running():
			await tween.finished
	_in_air.clear()


## Own cards leave the hand; an opponent's leave the top of their stack.
func _animate_play(e: Dictionary, seat: int, count: int) -> void:
	motion_status.text = "%s → стопка · %d" % [_view.seat_name(seat), count]
	var mine := seat == _view.me() and seat >= 0
	var sources: Array = []
	if mine:
		var played := _ints(e.get("cards", []))
		sources = hand.take_flight_sources(played)
		for c in played:
			_shown_hand.erase(c)
	picker.hide()
	trick.claim_label.text = Cards.claim_text(int(e.get("rank", _view.deal().get("claim", 0))), count)
	var outgoing := trick.outgoing_packet()
	var stored_count := int(trick.pile_view.card_count) + trick.packet_count
	var targets := trick.prepare_landing(count, int(e.get("rank", _view.deal().get("claim", -1))))
	if sources.is_empty():
		sources = _stack_sources(seat, count, targets.size())
	# Wait for the containers to assign the actual landing positions.
	await get_tree().process_frame
	await get_tree().process_frame
	if not is_inside_tree():
		return
	await motion.fly_packet(sources, targets, outgoing, trick.pile_view, stored_count)
	if mine and is_inside_tree():
		# The rest of the hand closes the gaps.
		hand.show_incoming(_shown_hand, [])
		_shown_cards = _shown_hand.size()
		_show_own_counts(_shown_cards, _shown_minus)


## `n` flights carry `count` cards off an opponent's hand stack between them.
func _stack_sources(seat: int, count: int, n: int) -> Array:
	var node: TableSeat = _seat_nodes.get(seat)
	var shares := _shares(count, n)
	var sources: Array = []
	for i in n:
		if node == null:
			sources.append({"rect": Rect2(_place_of(seat) - Vector2(36, 52), Vector2(72, 104))})
		else:
			sources.append({"rect": node.stack_rect, "depart": node.add_cards.bind(-shares[i])})
	return sources


## The pile flies to the loser: the opened card first, then the stack peels off from the top.
## Own cards open up on the way and land on their places in the hand.
func _animate_collect(e: Dictionary, seat: int, count: int) -> void:
	motion_status.text = "Стопка → %s · %d" % [_view.seat_name(seat), count]
	var loose := trick.loose_sources()
	var node: TableSeat = _seat_nodes.get(seat)
	var mine := seat == _view.me() and seat >= 0 and e.has("cards")
	var flights: Array = []
	if mine:
		var cards := _ints(e["cards"])
		var opened := int(loose[0].get("card", -1)) if not loose.is_empty() else -1
		if cards.has(opened):
			# The opened card lies on top: it leads.
			cards.erase(opened)
			cards.push_front(opened)
		_shown_hand.append_array(cards)
		var targets := hand.show_incoming(_shown_hand, cards)
		var gap := motion.spacing(cards.size(), motion.deal_stagger_sec, motion.collect_span_sec)
		for i in cards.size():
			var flight := {"target": targets[i], "card": cards[i], "face_to": true, "match": true, "delay": i * gap, "land": _own_card_landed}
			_take_from_table(flight, loose, i, 1)
			flights.append(flight)
	else:
		var n := mini(count, motion.max_flying)
		var shares := _shares(count, n)
		var gap := motion.spacing(n, motion.deal_stagger_sec, motion.collect_span_sec)
		for i in n:
			var flight := {"delay": i * gap}
			if node != null:
				flight["to"] = node.landing_rect
				flight["land"] = node.add_cards.bind(shares[i])
			else:
				flight["to"] = Rect2(_place_of(seat) - Vector2(20, 28), Vector2(40, 56))
			_take_from_table(flight, loose, i, shares[i])
			flights.append(flight)
	var tween := motion.fly_cards(flights, motion.collect_sec, motion.collect_lift_px)
	if tween != null:
		await tween.finished
	if not is_inside_tree():
		return
	trick.pile_view.card_count = 0
	if count >= big_pile:
		var receiver: Control = hand.fan if node == null else node
		motion.shake(receiver)


## The i-th card off the felt: loose pieces first, then the pile's top layers (`share` cards each).
func _take_from_table(flight: Dictionary, loose: Array, i: int, share: int) -> void:
	if i < loose.size():
		var piece: Dictionary = loose[i]
		flight["from"] = piece["rect"]
		flight["depart"] = piece["depart"]
		if piece.has("card") and int(flight.get("card", piece["card"])) == int(piece["card"]):
			flight["card"] = int(piece["card"])
			flight["face_from"] = true
		return
	var pile := trick.pile_view
	flight["from"] = pile.top_rect_global
	flight["turn"] = PI * 0.5
	flight["depart"] = func() -> void: pile.card_count -= share


## Deck → player, one card after another. The next player's cards leave as soon as these are off
## the deck, so a deal flows round the table.
func _animate_draw(e: Dictionary, seat: int, count: int) -> void:
	motion_status.text = "Колода → %s · +%d" % [_view.seat_name(seat), count]
	var mine := seat == _view.me() and seat >= 0 and e.has("cards")
	var gap := motion.deal_stagger_sec
	var flights: Array = []
	if mine:
		var cards := _ints(e["cards"])
		_shown_hand.append_array(cards)
		var targets := hand.show_incoming(_shown_hand, cards)
		for i in cards.size():
			flights.append({"from": deck_stack.top_rect_global, "target": targets[i], "card": cards[i], "face_to": true,
				"match": true, "delay": i * gap, "depart": _deal_one, "land": _own_card_landed})
	else:
		var node: TableSeat = _seat_nodes.get(seat)
		for i in count:
			var flight := {"from": deck_stack.top_rect_global, "delay": i * gap, "depart": _deal_one}
			if node != null:
				flight["to"] = node.landing_rect
				flight["land"] = node.add_cards.bind(1)
			else:
				flight["to"] = Rect2(_place_of(seat) - Vector2(20, 28), Vector2(40, 56))
			flights.append(flight)
	var tween := motion.fly_cards(flights, motion.deal_sec, motion.deal_lift_px)
	if tween == null:
		return
	_in_air.append(tween)
	await get_tree().create_timer(flights.size() * gap).timeout


## «Четвёрка»: everybody sees it full screen; the cards fold and leave towards their rank.
func _animate_four(e: Dictionary, seat: int) -> void:
	var rank := int(e.get("rank", 0))
	motion_status.text = "%s · четвёрка %s · −1" % [_view.seat_name(seat), Cards.plural(rank)]
	var cards: Array[int] = []
	for suit in 4:
		cards.append(rank * 4 + suit)
	var mine := seat == _view.me() and seat >= 0
	var node: TableSeat = _seat_nodes.get(seat)
	var sources: Array = []
	if mine:
		for source in hand.take_flight_sources(cards):
			sources.append(source["rect"])
		for c in cards:
			_shown_hand.erase(c)
		_shown_cards = _shown_hand.size()
		_show_own_counts(_shown_cards, _shown_minus)
		# The rest of the hand closes up behind the dimmed screen.
		hand.show_incoming(_shown_hand, [])
	elif node != null:
		var top := node.stack_rect()
		for i in 4:
			sources.append(top)
		node.add_cards(-4)
	if sources.is_empty():
		sources.append(Rect2(_place_of(seat) - Vector2(36, 52), Vector2(72, 104)))
	var who := "%s · %s" % [_view.seat_name(seat), Cards.claim_text(rank, 4)]
	await four_burst.play("Четвёрка!", who, "−1 · карты выбывают из игры", cards, sources, mine and sources.size() == 4, rank_strip.global_center(rank))
	if not is_inside_tree():
		return
	_shown_dead[rank] = seat
	rank_strip.set_state(_shown_dead, -1)
	rank_strip.pulse(rank)
	if mine:
		_shown_minus += 1
		_show_own_counts(_shown_cards, _shown_minus)
	elif node != null:
		node.add_minus(1)
	_offer_hint("four")


## After a play: the player's hand on screen is empty, so the next move can only be a check.
func _hand_emptied(seat: int) -> bool:
	if seat < 0:
		return false
	if seat == _view.me():
		return _shown_hand.is_empty()
	var node: TableSeat = _seat_nodes.get(seat)
	return node != null and node.cards_shown() == 0


## Seat the next `turn` event after `index` passes the move to (-1 when none follows).
static func _next_turn(events: Array, index: int) -> int:
	for i in range(index + 1, events.size()):
		if str(events[i].get("t", "")) == "turn":
			return int(events[i].get("to", -1))
	return -1


## «Блеф!» / «Правда!»: the opened card turns over, then the stamp says whose claim it was and
## who takes the pile; the rings spread from the player who takes it.
func _animate_verdict(e: Dictionary) -> void:
	var truth := bool(e.get("truth", false))
	var loser := int(e.get("loser", -1))
	# The view before the check still names the player whose claim is checked.
	var claimant := int(_view.deal().get("last", -1)) if truth else loser
	await trick.show_check(e)
	if not is_inside_tree():
		return
	var me := _view.me()
	motion_status.text = "%s · %s" % [_view.seat_name(claimant), "правда" if truth else "блеф"]
	_log.info("verdict", {"truth": truth, "claimant": claimant, "loser": loser, "count": int(e.get("count", 0))})
	# Why: the opened card under the claim that stays on the felt («Маша блефует: открыта семёрка»).
	var opened := Cards.opened_text(Cards.rank_of(int(e.get("card", 0))))
	var who: String
	if truth:
		who = "Ваша заявка — правда: %s" % opened if claimant == me else "%s · правда: %s" % [_view.seat_name(claimant), opened]
	else:
		who = "Ваш блеф раскрыт: %s" % opened if claimant == me else "%s блефует: %s" % [_view.seat_name(claimant), opened]
	var pile := Cards.cards_word(int(e.get("count", 0)))
	var note: String
	if truth:
		note = "Проверка не удалась — стопку забираете вы · %s" % pile if loser == me else "Стопку забирает проверявший — %s · %s" % [_view.seat_name(loser), pile]
	else:
		note = "Стопку забираете вы · %s" % pile if loser == me else "Стопку забирает %s · %s" % [_view.seat_name(loser), pile]
	await table_news.play("Правда!" if truth else "Блеф!", who, note, truth_color if truth else bluff_color,
		trick.reveal_rect_global(), _place_of(loser), verdict_hold_sec)
	_offer_hint("verdict")


## «Последние карты!»: the packet flares, rings spread from the player, the stamp says the next
## move is a check.
func _animate_last_cards(seat: int, next: int) -> void:
	var mine := seat == _view.me()
	motion_status.text = "%s · последние карты" % _view.seat_name(seat)
	_log.info("last_cards", {"seat": seat, "next": next})
	trick.alarm_packet()
	var who := "Ваша рука пуста" if mine else "%s · рука пуста" % _view.seat_name(seat)
	var note := "Ваш ход — только проверка" if next >= 0 and next == _view.me() else "Следующий ход — только проверка"
	await table_news.play("Последние карты!", who, note, last_cards_color, trick.packet_rect_global(), _place_of(seat))
	_offer_hint("last_cards")


## «Без карт!»: the player leaves the deal; their seat greys out once the stamp lifts.
func _animate_out(seat: int) -> void:
	var mine := seat == _view.me() and seat >= 0
	var node: TableSeat = _seat_nodes.get(seat)
	var minus := _shown_minus if mine else (node.minus_shown() if node != null else 0)
	motion_status.text = "%s · выход из раздачи" % _view.seat_name(seat)
	_log.info("out", {"seat": seat, "minus": minus})
	var who := "Вы выходите из раздачи" if mine else "%s выходит из раздачи" % _view.seat_name(seat)
	await table_news.play("Без карт!", who, "Минусы: %d" % minus, out_color, trick.packet_rect_global(), _place_of(seat))
	if node != null and is_inside_tree():
		node.show_gone("вышел")


func _deal_one() -> void:
	_show_deck(_shown_deck - 1)


func _own_card_landed() -> void:
	_shown_cards += 1
	_show_own_counts(_shown_cards, _shown_minus)


func _show_deck(count: int) -> void:
	_shown_deck = maxi(0, count)
	deck_stack.count = _shown_deck
	deck_label.text = "%d" % _shown_deck


func _show_own_counts(cards: int, minus: int) -> void:
	var me := _view.seat(_view.me())
	if _view.me() < 0 or not bool(me.get("alive", true)):
		return
	hand_head_label.text = "На руках · %d" % cards
	own_minus_badge.count = minus


## `total` split into `parts` near-equal whole shares.
static func _shares(total: int, parts: int) -> Array[int]:
	var out: Array[int] = []
	for i in parts:
		out.append(floori(float((i + 1) * total) / parts) - floori(float(i * total) / parts))
	return out


static func _ints(values: Array) -> Array[int]:
	var out: Array[int] = []
	for v in values:
		out.append(int(v))
	return out


func _place_of(seat: int) -> Vector2:
	if seat == _view.me():
		return hand.global_center()
	var node: TableSeat = _seat_nodes.get(seat)
	return node.center_global() if node != null else trick.center_global()


# ------------------------------------------------------------------ reactions

func _open_reactions() -> void:
	menu_dialog.close()
	var opponents: Array = []
	for s in _opponents():
		opponents.append({"seat": int(s["seat"]), "name": str(s.get("name", ""))})
	reactions_sheet.open_sheet(opponents)


func _send_reaction(kind: String, id: int, target: int) -> void:
	var now := Time.get_ticks_msec() / 1000.0
	_sent = _sent.filter(func(t: float) -> bool: return now - t < reaction_set.window_sec)
	if (not _sent.is_empty() and now - _sent.back() < reaction_set.gap_sec) or _sent.size() >= reaction_set.max_in_window:
		online_events.ev_toast.emit(MatchOps.error_text("reaction_rate"))
		return
	_sent.append(now)
	match_events.ev_intent.emit(MatchOps.REACT, {"kind": kind, "id": id, "target": target})


func _on_reaction(data: Dictionary) -> void:
	var seat := int(data.get("seat", -1))
	var kind := str(data.get("kind", ""))
	var id := int(data.get("id", 0))
	var target := int(data.get("target", -1))
	var author := _view.seat(seat)
	if _muted.has(str(author.get("id", ""))):
		return
	var text := reaction_set.text(kind, id)
	var icon := reaction_set.icon(kind, id)
	if kind == "throw":
		_show_bubble(target, "", icon)
		_show_bubble(seat, "→ %s" % _view.seat_name(target), null)
	else:
		_show_bubble(seat, text, icon)


func _show_bubble(seat: int, text: String, icon: Texture2D) -> void:
	if seat == _view.me():
		motion_status.text = "Вы: %s" % (text if not text.is_empty() else "реакция")
		_own_reaction_until = Time.get_ticks_msec() / 1000.0 + own_reaction_sec
		return
	var node: TableSeat = _seat_nodes.get(seat)
	if node != null:
		node.show_reaction(text, icon)


# ------------------------------------------------------------------ dialogs

func _open_history() -> void:
	menu_dialog.close()
	for child in history_list.get_children():
		child.queue_free()
	for line in _history_lines():
		var note := note_scene.instantiate() as Label
		history_list.add_child(note)
		note.text = line
		note.theme_type_variation = &"Label"
	history_dialog.open_dialog("История ходов")


func _history_lines() -> PackedStringArray:
	var out: PackedStringArray = []
	for e in _view.data.get("history", []):
		var who := _view.seat_name(int(e.get("seat", -1)))
		match str(e.get("t", "")):
			"deal":
				out.append("— Раздача %d —" % int(e.get("count", 0)))
			"play":
				var claim := Cards.claim_text(int(e.get("rank", 0)), int(e.get("count", 0)))
				out.append(("%s объявляет: %s" if bool(e.get("open", false)) else "%s переводит: %s") % [who, claim])
			"reveal":
				out.append("%s открывает %s · %s · стопку забирает %s" % [who, Cards.label(Cards.rank_of(int(e.get("card", 0)))),
					"правда" if bool(e.get("truth", false)) else "блеф", _view.seat_name(int(e.get("loser", -1)))])
			"four":
				out.append("%s · четвёрка %s → −1" % [who, Cards.plural(int(e.get("rank", 0)))])
			"out":
				out.append("%s вышел из раздачи" % who)
			"eliminated":
				out.append("%s выбывает из серии" % who)
	return out


func _open_rank_info(rank: int) -> void:
	var dead := _view.dead_ranks()
	var body := "В игре. Доступен для заявки в новом круге."
	if dead.has(rank):
		body = "Четвёрка собрана · %s · −1. Заявка недоступна." % _view.seat_name(int(dead[rank]))
	rank_dialog.open_dialog("Номинал %s" % Cards.label(rank), body)


func _open_player(seat: int) -> void:
	_player_seat = seat
	var s := _view.seat(seat)
	var public := _view.kind() == "public"
	var is_bot := bool(s.get("bot", false))
	player_avatar.setup(int(s.get("avatar", 0)), str(s.get("name", "")))
	var minus: PackedStringArray = []
	for r in s.get("minus", []):
		minus.append(Cards.label(int(r)))
	player_cards.setup("Карты в руке", str(int(s.get("cards", 0))))
	player_minus.setup("Открытые минусы", " · ".join(minus) if not minus.is_empty() else "0")
	player_respect.setup("Уважение", str(int(s.get("respect", 0))))
	mute_button.text = "Включить реакции" if _muted.has(str(s.get("id", ""))) else "Заглушить реакции"
	friend_button.visible = not is_bot and _view.kind() != "lesson"
	report_button.visible = public
	block_button.visible = public
	player_dialog.open_dialog(str(s.get("name", "")), "За столом")


func _toggle_mute() -> void:
	var id := str(_view.seat(_player_seat).get("id", ""))
	if _muted.has(id):
		_muted.erase(id)
	else:
		_muted.append(id)
	player_dialog.close()
	online_events.ev_toast.emit("Реакции игрока заглушены" if _muted.has(id) else "Реакции игрока включены")


func _add_friend() -> void:
	online_events.ev_add_friend.emit(str(_view.seat(_player_seat).get("id", "")))
	player_dialog.close()


func _report(reason: String) -> void:
	report_dialog.close()
	online_events.ev_report.emit(str(_view.seat(_player_seat).get("id", "")), reason)


func _block_player() -> void:
	player_dialog.close()
	online_events.ev_block.emit(str(_view.seat(_player_seat).get("id", "")))


func _open_leave() -> void:
	menu_dialog.close()
	var body := "Бот займёт ваше место до конца партии."
	if _view.fee() > 0:
		body = "Взнос сгорает. Бот доиграет без выплаты выигрыша."
	elif _view.kind() == "lesson":
		body = "Учебную раздачу можно пройти позже из аккаунта."
	leave_dialog.open_dialog("Покинуть стол?", body, "Остаться", "Покинуть стол")


func _leave_table() -> void:
	leave_dialog.close()
	_log.info("leave", {"phase": _view.phase()})
	match_events.ev_leave.emit("friends" if _view.kind() == "friends" else "")


func _round_title() -> String:
	var me := _view.seat(_view.me())
	var out: Array = _view.result().get("out", [])
	var title := "Вы выбыли" if out.has(float(_view.me())) or out.has(_view.me()) else "Раздача %d" % int(_view.data.get("deal_no", 0))
	if not bool(me.get("alive", true)) and not out.has(float(_view.me())):
		title = "Наблюдение · раздача %d" % int(_view.data.get("deal_no", 0))
	return "%s · дальше через %d с" % [title, int(ceilf(_next_left))]


func _open_round() -> void:
	var v := _view
	var res := v.result()
	_next_left = float(v.data.get("next_left", 0))
	for child in round_list.get_children():
		child.queue_free()
	var standings: Array = res.get("standings", [])
	var out: Array = res.get("out", [])
	for i in standings.size():
		var s: Dictionary = standings[i]
		var seat := int(s.get("seat", -1))
		var line := line_scene.instantiate() as ListLine
		round_list.add_child(line)
		var gone := out.has(float(seat)) or out.has(seat)
		line.setup("%d. %s" % [i + 1, v.seat_name(seat)], "−%d%s" % [int(s.get("minus", 0)), " · выбыл" if gone else ""])
	var alive := bool(v.seat(v.me()).get("alive", true))
	var ready := bool(v.seat(v.me()).get("ready", false))
	var deal_no := int(v.data.get("deal_no", 0))
	var primary := "Следующая раздача"
	if not alive:
		primary = "Наблюдать за следующей раздачей"
	elif ready or _round_ready_sent == deal_no:
		primary = "Ждём остальных…"
	round_dialog.open_dialog(_round_title(), "Все 13 номиналов собраны. Выбывают все, у кого больше всего минусов.", primary, "На главную" if not alive else "")
	round_dialog.primary_button.disabled = alive and (ready or _round_ready_sent == deal_no)


func _on_round_primary() -> void:
	var v := _view
	if bool(v.seat(v.me()).get("alive", true)):
		_round_ready_sent = int(v.data.get("deal_no", 0))
		match_events.ev_intent.emit(MatchOps.NEXT, {})
		round_dialog.primary_button.disabled = true
		round_dialog.primary_button.text = "Ждём остальных…"
	else:
		round_dialog.hide()


# ------------------------------------------------------------------ misc

func _on_error(code: String) -> void:
	_move_pending = false
	_return_pending = false
	_render()
	if code == "offline":
		return
	online_events.ev_toast.emit(MatchOps.error_text(code))


func _on_connection(online: bool) -> void:
	if not is_inside_tree() or is_queued_for_deletion():
		return
	if online:
		offline_dialog.hide()
	else:
		offline_dialog.open_dialog("Связь потеряна", "Возвращаемся к столу. Пока вас нет, за вас ходит бот.")


func _update_wide() -> void:
	if side_left.visible:
		_render_side()
