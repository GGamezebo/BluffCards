extends IScene

## Game table (concept/design «Игровой стол», «Новый круг», «Перевод», «Выбор карты», «Вскрытие»,
## «Добор и четвёрки», «Итог раздачи», «Наблюдение», «Вылет», «Реакции», «Карточка соперника»,
## «Переподключение», «Игрок отошёл», «Выход из партии»). Pure view of the server's table view
## plus local choices (selected cards, claim, picking a card). Moves go out as MatchEvents intents.
## Server events play as flights first; the new view replaces the old one when they land.

const FeltLight = preload("res://src/game/scenes/table/felt_light.gd")

@export var table_view: TableView
@export var match_events: MatchEvents
@export var online_events: OnlineEvents
@export var reaction_set: ReactionSet
## Decks with a lady on the back: the table deals with one of them, picked when it opens.
@export var deck_backs: DeckBacks
@export var log_settings: LogSettings
## Shown when the scene runs alone (F6).
@export var demo_view: TableView

@export_group("Layout")
@export var title_label: Label
@export var deal_label: Label
@export var menu_button: Button
## Title plate between the settings gear and «…»: scaled down (never up) to fit between them.
@export var title_plate: Control
## Centring box of the plate, scaled around its middle (a container would reset the plate's own scale).
@export var title_holder: Control
## Gap kept between the title plate and the gear / «…» on each side.
@export var title_gap: float = 8.0
## Ranks of the deal. No strip on the table: it slides out under the title only while a collected
## four flies into its rank, then hides (`burn_strip`).
@export var rank_strip: RankRow
@export var burn_strip: Control
@export var seats_layer: Control
## Minimal club table behind tables of 4 and 6 (dark backdrop, one brown rail, teal felt).
@export var club_room: ClubRoom
## Area between the side panels: the club room centres its window and table on it.
@export var room_area: Control
## Decor of the other tables (city band, cloth frame and fill), hidden in the club room.
@export var classic_layers: Array[CanvasItem] = []
## Frame over the hand: the gold frame of the concept in the club room (`NoirClubHandFrame`).
@export var hand_frame: Control
@export var hand_frame_type: StringName = &"NoirHandFrame"
@export var club_hand_frame_type: StringName = &"NoirClubHandFrame"
## Opacity of the hand frame in the club room (the concept's frame is bright gold); other tables
## keep the frame's own `modulate`.
@export_range(0.0, 1.0) var club_hand_frame_alpha: float = 1.0
## Petrol cloth with the deck, the packet and the hand (`hand_area` takes its lower part).
@export var cloth: Control
@export var hand_area: Control
## Soft light behind the hand, visible only while playing cards is available.
@export var hand_turn_light: FeltLight
## Clip of the hand cards inside the hand frame.
@export var hand_mask: Panel
## Deck count: a round token (`NoirCountToken`) on the middle of the deck's bottom edge.
@export var deck_label: Label
@export var deck_stack: CardStack
## Both count tokens (deck, pile) are this share of the deck card's width across.
@export_range(0.2, 0.8) var count_token_share: float = 0.4
@export var trick: TrickView
## Event line over the cloth while table events play («Маша → стопка · 3», «Ходит Вера»).
@export var motion_status: Label
@export var status_panel: Control
## Off: the line stays hidden (the turn glow, the bubbles and the flights already tell it).
@export var show_status_line: bool = false
## First-time hints: each one once per device, so a newcomer learns the game while playing.
@export var hint_panel: TableHint
@export var hint_texts: TableHintTexts
## Ids of the hints already shown (not used when the scene runs alone: F6 shows every hint).
@export var hints_path: String = "user://seen_hints.cfg"
## Own cards and minuses at the right of the bottom bar.
@export var hand_head_label: Label
@export var own_minus_badge: Control
@export var own_minus_label: Label
## Centre of the bottom bar: whose turn and the timer; its tooltip says what to do now. It gives way
## to the gold «Перевести» / «Объявить» once cards are chosen.
@export var turn_plate: PanelContainer
@export var turn_label: Label
@export var turn_seconds: Label
## Existing hourglass softly pulses while an action awaits the server.
@export var turn_hourglass: TextureRect
@export var wait_pulse_sec: float = 0.65
@export_range(0.0, 1.0) var wait_pulse_alpha: float = 0.35
@export var reactions_button: Button
@export var hand: HandView
@export var picker: RankRow
@export var check_button: Button
@export var transfer_button: Button
@export var declare_button: Button
## Count of chosen cards on the action buttons.
@export var transfer_badge: Label
@export var declare_badge: Label
## Turn timer of the bottom bar: a glowing outline around the plate or the gold action button,
## melting clockwise from the top middle.
@export var turn_glow: TurnGlow
@export var action_light: FeltLight
@export var back_button: Button
@export var side_left: Control
@export var side_right: Control
@export var history_side: VBoxContainer
@export var quick_side: VBoxContainer
@export var motion: TableMotion
@export var four_burst: FourBurst
@export var table_news: TableNews
@export var reactions_sheet: ReactionsSheet
## Sounds of the table: its parts report their moments, the table leads them here.
@export var sfx: TableSfx

@export_group("Dialogs")
@export var menu_dialog: ModalDialog
@export var menu_history: Button
@export var menu_reactions: Button
@export var menu_leave: Button
@export var history_dialog: ModalDialog
@export var history_list: VBoxContainer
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
## Sound settings: the gear left of the title plate, mirrored to «…». The match, its events and the
## turn timer go on while the dialog is open.
@export var settings_button: SettingsButton
@export var settings_dialog: SettingsDialog

@export_group("Templates")
@export var seat_scene: PackedScene
## Round portraits for the four- and six-player club layouts.
@export var club_seat_scene: PackedScene
@export var line_scene: PackedScene
@export var note_scene: PackedScene

@export_group("Tuning")
## Opponents per row; more of them sit in a second row.
@export var seats_per_row: int = 6
@export var seat_max_width: float = 160.0
@export var seat_gap: float = 10.0
## Room over a portrait for the claim bubble.
@export var seat_top_room: float = 52.0
## Height of a seat's plate (name, cards, timer) under the portrait.
@export var seat_plate_height: float = 100.0
## The seats stand on an arc: the end seats sit this much lower than the middle one.
@export var arc_depth: float = 46.0
@export var arc_depth_rows: float = 18.0
## Hand height: this share of the cloth, clamped.
@export_range(0.2, 0.6) var hand_share: float = 0.37
@export var hand_min: float = 300.0
@export var hand_max: float = 470.0
## Landscape screens (PC, web) are short: smaller seats and a lower hand leave the packet room.
@export var seat_max_width_wide: float = 150.0
@export_range(0.2, 0.6) var hand_share_wide: float = 0.34
@export var hand_min_wide: float = 230.0
## Portrait: opponents shrink so the board keeps at least this height (the full 5×3 rank picker).
@export var board_min_portrait: float = 316.0
## …but a seat never gets narrower than this; past it the picker shrinks instead.
@export var seat_min_width: float = 126.0
## Room the opening rank picker keeps from the board edges.
@export var picker_margin: float = 12.0
## Where the picker sits down the board: 0 top … 0.5 middle (the deck lies low left).
@export_range(0.0, 1.0) var picker_valign: float = 0.0
## The rank strip stays this long after the last four of a batch lands, then fades.
@export var burn_hold_sec: float = 0.8
@export var burn_fade_sec: float = 0.25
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

@export_group("Club room")
## Table sizes (players at the start of the match) that play in the club room; others keep the city band.
@export var club_seat_counts: PackedInt32Array = PackedInt32Array([4, 6])
## Phone portrait: every seat, the board, the hand and the bar where the mocks have them (mock px).
@export var club_layout: ClubLayout
## Landscape: the widest seat (px; the seats keep the phone proportions of `club_layout`).
@export var club_seat_width_wide_3: float = 176.0
@export var club_seat_width_wide_5: float = 150.0
## Landscape: gap between the lowest plates (or the rail's lower edge) and the top of the cloth.
@export var club_rail_gap: float = 6.0
## Clip of the hand in the club room: the shape inside `NoirClubHandFrame`.
@export var club_hand_mask_type: StringName = &"NoirClubHandMask"
## Phone portrait: empty room above the top bar and below the bottom bar of a screen taller than the
## mock (first and last rows of the safe frame); the bottom bar's height comes off that room.
@export var club_pad_top: Control
@export var club_pad_bottom: Control
@export var bottom_bar: Control

var _listener := EventListener.new()
var _title_fit_queued := false
var _log: LogChannel
var _view := TableView.new()
var _queue: Array = []
var _busy: bool = false
var _hand_replay_busy: bool = false
var _away: bool = false
var _return_pending: bool = false
var _move_pending: bool = false
var _wait_pulse: Tween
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
var _deck_back: Texture2D
## Club room or city band: fixed by the table size of the first view, so a player leaving never
## switches the interior.
var _club_seats: int = -1
var _club: bool = false
var _room_queued: bool = false
## Club seats: top middle of the rail in seats layer coordinates (`apex`), plate scale (`k`).
var _rail: Dictionary = {}
## The hand frame's own opacity, read before the club room first changes it.
var _hand_frame_alpha: float = -1.0
## The deck's own layout from the scene (offsets of the deck and its stack; stack scale), put back
## when the club phone layout gives way.
var _deck_home: Dictionary = {}
## Club phone layout: the rank picker's box on the board (trick space); empty = the whole board.
var _picker_box := Rect2()
## What the club phone layout changes, as the scene has it (restored on other screens and tables):
## offsets of the hand frame, clip and cards, the deck and its pill; the clip look; the bar height.
var _hand_mask_type: StringName = &""


func initialize(data: Dictionary) -> void:
	_log = LogChannel.new("table", log_settings)
	_club_seats = -1
	_club = false
	_deck_back = deck_backs.pick() if deck_backs != null else null
	_apply_deck_back()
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
	_listener.add(settings_button.pressed, func() -> void:
		settings_dialog.open_settings()
		_log.info("settings_open", settings_dialog.levels_summary()))
	_listener.add(settings_dialog.ev_closed, func() -> void: _log.info("settings_close", settings_dialog.levels_summary()))
	_listener.add(menu_history.pressed, _open_history)
	_listener.add(menu_reactions.pressed, _open_reactions)
	_listener.add(menu_leave.pressed, _open_leave)
	_listener.add(reactions_button.pressed, _open_reactions)
	_listener.add(picker.ev_rank_pressed, func(rank: int) -> void:
		_claim = rank
		_render()
	)
	_listener.add(hand.ev_fan_fitted, hand_turn_light.fit_cards)
	_listener.add(hand.ev_selection_changed, func(sel: Array) -> void:
		_selected.assign(sel)
		_render_controls()
	)
	_listener.add(trick.ev_pick, _on_pick)
	_listener.add(trick.ev_card_size_changed, func(dimensions: Vector2) -> void:
		if _club:
			hand.set_open_cards(dimensions)
	)
	_connect_sounds()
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
	_listener.add(seats_layer.resized, _place_seats)
	_listener.add(seats_layer.get_parent().resized, func() -> void: _place_seats.call_deferred())
	_listener.add(cloth.resized, _fit_cloth)
	_listener.add((deck_stack.get_parent() as Control).resized, func() -> void: _place_deck_count.call_deferred())
	_listener.add(trick.resized, _fit_picker)
	_listener.add(trick.resized, _queue_room)
	_listener.add(club_room.resized, _queue_room)
	_listener.add(club_room.resized, func() -> void: _place_seats.call_deferred())
	_fit_cloth()
	_listener.add(title_plate.item_rect_changed, _queue_fit_title)
	_listener.add(title_holder.item_rect_changed, _queue_fit_title)
	_listener.add(settings_button.item_rect_changed, _queue_fit_title)
	_queue_fit_title()
	_listener.add(side_left.visibility_changed, _update_wide)
	_update_wide()
	_sync_presence(table_view.data)
	_apply(table_view.data, [])
	if not table_view.entrance_events.is_empty():
		var entrance := table_view.entrance_events.duplicate(true)
		table_view.entrance_events.clear()
		_deal_entrance(entrance)
	_log.info("open", {"kind": _view.kind(), "mode": _view.mode(), "seats": _view.seats().size()})


## The table's parts say what happens; `TableSfx` decides how it sounds.
func _connect_sounds() -> void:
	var cues := sfx.cues
	_listener.add(hand.ev_card_flicked, sfx.card_flicked)
	_listener.add(hand.ev_closed_up, sfx.play.bind(cues.hand_closed))
	_listener.add(motion.ev_card_left, sfx.card_left)
	_listener.add(motion.ev_card_landed, sfx.card_landed)
	_listener.add(motion.ev_token_left, sfx.token_left)
	_listener.add(motion.ev_token_landed, sfx.token_landed)
	_listener.add(trick.ev_card_hovered, sfx.play.bind(cues.card_hovered))
	_listener.add(trick.ev_card_flipped, sfx.play.bind(cues.card_flipped))
	_listener.add(trick.ev_verdict, sfx.verdict)
	_listener.add(table_news.ev_slammed, sfx.play.bind(cues.stamp))
	_listener.add(four_burst.ev_card_gathered, func(i: int) -> void: sfx.play(cues.four_gathered, i))
	_listener.add(four_burst.ev_news_popped, sfx.play.bind(cues.four_news))
	_listener.add(four_burst.ev_folded, sfx.play.bind(cues.four_folded))
	_listener.add(four_burst.ev_left, sfx.play.bind(cues.four_left))


func _deal_entrance(events: Array) -> void:
	_busy = true
	_render_controls()
	_status("Тасуем и раздаём карты")
	# The dealt view is already on screen: rewind to an empty table, shuffle, deal it out.
	_begin_replay(events, table_view.data)
	sfx.play(sfx.cues.shuffle)
	await deck_stack.shuffle()
	if not is_inside_tree():
		return
	await _animate(events, true)
	if not is_inside_tree():
		return
	_busy = false
	_render()
	_pump()


func deinit() -> void:
	_set_wait_indicator(false)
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


func _queue_fit_title() -> void:
	if not _title_fit_queued:
		_title_fit_queued = true
		_fit_title.call_deferred()


## The plate stays centred; it shrinks only as much as the gear on the left and «…» on the right need.
func _fit_title() -> void:
	_title_fit_queued = false
	if not is_inside_tree():
		return
	var width := title_plate.size.x
	var centre := title_holder.get_global_rect().get_center().x
	var left := settings_button.get_global_rect().end.x + title_gap
	var right := menu_button.get_global_rect().position.x - title_gap
	var room := 2.0 * minf(centre - left, right - centre)
	var fit := clampf(room / width, 0.5, 1.0) if width > 0.0 else 1.0
	title_holder.pivot_offset_ratio = Vector2(0.5, 0.5)
	if not is_equal_approx(title_holder.scale.x, fit):
		title_holder.scale = Vector2(fit, fit)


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
			_status("")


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
	if _club_seats < 0 and not _view.is_empty():
		_set_interior(_view.seats().size())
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
	var deal_no := int(v.data.get("deal_no", 0))
	title_label.text = "%s - %s" % [v.title(), Cards.players_word(v.seats().size())]
	deal_label.text = "Миссия" if v.kind() == "lesson" else ("Раздача %d" % deal_no if v.mode() == "series" else "")
	deal_label.visible = not deal_label.text.is_empty()
	rank_strip.set_state(v.dead_ranks(), -1)
	_show_deck(int(d.get("deck", 0)))
	_render_seats()
	trick.render(v, _can_check())
	var me := v.seat(v.me())
	_show_own_minus((me.get("minus", []) as Array).size() if v.me() >= 0 else 0)
	if v.me() < 0:
		hand_head_label.text = "—"
		hand_head_label.tooltip_text = "Вы наблюдаете"
	elif not bool(me.get("alive", true)):
		hand_head_label.text = "—"
		hand_head_label.tooltip_text = "Вы выбыли · наблюдаете"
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
	var dense := order.size() > seats_per_row
	# The author of the last packet says its rank aloud over the portrait.
	var say := Cards.shout(int(d.get("claim", -1)), int(d.get("packet", 0))) if dphase == "reply" else ""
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
			node = (club_seat_scene if _club else seat_scene).instantiate() as TableSeat
			seats_layer.add_child(node)
			if _deck_back != null:
				node.hand_stack.back_texture = _deck_back
			node.ev_seat_pressed.connect(_open_player)
			_seat_nodes[seat] = node
		var acting := (dphase == "open" or dphase == "reply") and int(d.get("actor", -1)) == seat
		var target := dphase == "reply" and int(d.get("last", -1)) == seat
		var ratio := _turn_left / _turn_total if acting and _turn_total > 0.0 else -1.0
		node.setup(s, str(s.get("name", "")), acting, target, ratio, dense)
		node.set_say(say if target else "")
	_place_seats()


## Opponents in one row (two from seven on) on an arc: the middle seats higher, the ends lower.
func _place_seats() -> void:
	var order := _opponents()
	var n := order.size()
	var area := seats_layer.size
	if n == 0 or area.x <= 0.0:
		return
	if _club and (n == 3 or n == 5):
		_place_seats_club(order)
		return
	var rows := ceili(float(n) / seats_per_row)
	var per_row := ceili(float(n) / rows)
	var width := minf(seat_max_width_wide if _landscape() else seat_max_width, (area.x - (per_row - 1) * seat_gap) / per_row)
	var dense := rows > 1
	var head_k := 0.92 if dense else 1.1
	var depth := arc_depth_rows if dense else arc_depth
	if not _landscape():
		width = minf(width, maxf(seat_min_width, _seat_width_for_board(rows, head_k, depth)))
	var head := width * head_k
	var height := seat_top_room + head + seat_plate_height
	var row_step := height - seat_top_room * 0.5 + depth
	seats_layer.custom_minimum_size.y = (rows - 1) * row_step + height + depth + 8.0
	for i in n:
		var node: TableSeat = _seat_nodes.get(int(order[i]["seat"]))
		if node == null:
			continue
		var row := floori(float(i) / per_row)
		var in_row := mini(per_row, n - row * per_row)
		var j := i - row * per_row
		var middle := (in_row - 1) * 0.5
		var arc := 0.0 if middle == 0.0 else pow((j - middle) / middle, 2.0)
		var row_width := in_row * width + (in_row - 1) * seat_gap
		node.size = Vector2(width, height)
		node.position = Vector2((area.x - row_width) * 0.5 + j * (width + seat_gap), row * row_step + arc * depth)


## Widest seat whose rows still leave the board `board_min_portrait`. Seats and cloth share the
## frame's height left by its other rows; read from the frame, which holds still while they re-lay out.
func _seat_width_for_board(rows: int, head_k: float, depth: float) -> float:
	var height := (_seats_budget() - (rows - 1) * (depth - seat_top_room * 0.5) - depth - 8.0) / rows
	return (height - seat_top_room - seat_plate_height) / head_k


## Height the seats may take while the cloth keeps the board `board_min_portrait` and the hand.
func _seats_budget() -> float:
	var frame := seats_layer.get_parent() as Control
	var split := hand_area.get_parent() as Control
	var shared := frame.size.y
	for child in frame.get_children():
		var row := child as Control
		if row != null and row.visible and row != seats_layer and row != cloth:
			shared -= row.size.y
	var board := board_min_portrait + split.offset_top - split.offset_bottom
	var cloth_need := board / (1.0 - hand_share)
	cloth_need = clampf(cloth_need, board + hand_min, board + hand_max)
	return shared - cloth_need


## Club room: the opponents along the far rail as on the mocks (`club_layout`), the rail under them.
func _place_seats_club(order: Array) -> void:
	var seats: Array[TableSeat] = []
	for s in order:
		var seat_node: TableSeat = _seat_nodes.get(int(s["seat"]))
		if seat_node != null:
			seats.append(seat_node)
	if seats.size() != order.size():
		return
	if _landscape():
		_set_club_pad(0.0)
		_place_seats_club_wide(seats, order.size() == 3)
	else:
		_set_club_pad(_club_pad(_club_scale()))
		_place_seats_club_phone(seats, order.size() == 3)
	_queue_room()


## Portrait: each seat where the phone mock has it, y counted from the top of the safe frame; the
## rail's top middle at `ClubLayout.rail_top`, the cloth (deck, packet) from its lower edge on.
func _place_seats_club_phone(seats: Array[TableSeat], three: bool) -> void:
	var lay := club_layout
	var k := _club_scale()
	var origin := _club_origin(k)
	var layer := seats_layer.global_position
	var widths := lay.seat_widths(three)
	var drops := lay.seat_drops(three)
	var height := lay.seat_height(three) * k
	var x := lay.seat_margin(three)
	for j in seats.size():
		var w := widths[mini(j, widths.size() - 1)]
		var node := seats[j]
		node.set_body_height(height)
		node.size = Vector2(w * k, seat_top_room + height)
		node.position = origin + Vector2(x, lay.seat_top(three) + drops[mini(j, drops.size() - 1)]) * k - Vector2(0.0, seat_top_room) - layer
		x += w + lay.seat_gap(three)
	var apex := origin + Vector2(lay.width * 0.5, lay.rail_top) * k
	seats_layer.custom_minimum_size.y = maxf(0.0, apex.y + club_room.rail_reach() * k - layer.y)
	_rail = {"apex": apex - layer, "k": k, "power": club_room.rail_power, "main": Rect2(origin, Vector2(lay.width * k, room_area.size.y))}


## Landscape: the compact panels leave the upper part of the screen free for a wider arc.
func _place_seats_club_wide(seats: Array[TableSeat], three: bool) -> void:
	var lay := club_layout
	var n := seats.size()
	var area := seats_layer.size
	var widths := lay.seat_widths(three)
	var drops := lay.seat_drops(three)
	var gap := lay.seat_gap(three)
	var row := gap * (n - 1)
	var widest := 0.0
	var lowest := 0.0
	for j in n:
		row += widths[mini(j, widths.size() - 1)]
		widest = maxf(widest, widths[mini(j, widths.size() - 1)])
		lowest = maxf(lowest, drops[mini(j, drops.size() - 1)])
	var k := minf(club_room.fit_scale(room_area.size.x), area.x / row)
	k = minf(k, (club_seat_width_wide_3 if three else club_seat_width_wide_5) / widest)
	var h := lay.seat_height(three) * k
	# Spread the seats along the rail without increasing their height on short screens.
	var span := minf(club_room.size.x * (0.52 if three else 0.70), area.x * 1.5)
	var extra := maxf(0.0, span - row * k)
	var spacing := gap * k + extra / maxi(1, n - 1)
	var x := (area.x - row * k - extra) * 0.5
	var xs: Array[float] = []
	var corners := PackedVector2Array()
	for j in n:
		var w := widths[mini(j, widths.size() - 1)] * k
		xs.append(x)
		for edge in [x, x + w]:
			corners.append(Vector2(edge - area.x * 0.5, drops[mini(j, drops.size() - 1)] * k) / k)
		x += w + spacing
	var rail_width := maxf(room_area.size.x, club_room.size.x * 0.80)
	var fit := club_room.fit_rail(corners, rail_width * 0.5 / k)
	var lift := fit.x * k
	seats_layer.custom_minimum_size.y = seat_top_room + h + maxf(lowest * k, lift + club_room.rail_reach() * k) + club_rail_gap
	for j in n:
		var node := seats[j]
		node.set_body_height(h)
		node.size = Vector2(widths[mini(j, widths.size() - 1)] * k, seat_top_room + h)
		node.position = Vector2(xs[j], drops[mini(j, drops.size() - 1)] * k)
	var rail_rect := club_room.get_global_rect()
	rail_rect.position.x += (rail_rect.size.x - rail_width) * 0.5
	rail_rect.size.x = rail_width
	_rail = {"apex": Vector2(area.x * 0.5, seat_top_room + h + lift), "k": k, "power": fit.y, "main": rail_rect}


## Mock px → screen px of the phone layout: the main column width over the mock width, smaller
## only when the safe frame is too short for the mock.
func _club_scale() -> float:
	var frame := seats_layer.get_parent() as Control
	return minf(room_area.size.x / club_layout.width, frame.size.y / club_layout.fit_height)


## Global point of the mock's top left: the mock centred on the main column, its frame top on the
## top of the safe frame below the empty room.
func _club_origin(k: float) -> Vector2:
	var frame := seats_layer.get_parent() as Control
	var main := room_area.get_global_rect()
	return Vector2(main.position.x + (main.size.x - club_layout.width * k) * 0.5, frame.global_position.y + _club_pad(k) * club_layout.pad_top_share - club_layout.frame_top * k)


## Empty room of a portrait frame taller than the mock at scale `k` (split by `pad_top_share`
## above the top bar and below the bottom bar), less what the bottom bar takes over the mock's.
func _club_pad(k: float) -> float:
	var frame := seats_layer.get_parent() as Control
	var bar := maxf(0.0, bottom_bar.size.y - club_layout.bar_height * k) if bottom_bar != null else 0.0
	return clampf(frame.size.y - club_layout.fit_height * k - bar, 0.0, club_layout.max_padding * k)


func _set_club_pad(pad: float) -> void:
	var top := pad * club_layout.pad_top_share
	for pair in [[club_pad_top, top], [club_pad_bottom, pad - top]]:
		var node := pair[0] as Control
		if node != null and not is_equal_approx(node.custom_minimum_size.y, float(pair[1])):
			node.custom_minimum_size.y = float(pair[1])


## Fixes the interior by the table size of the first view.
func _set_interior(players: int) -> void:
	_club_seats = players
	_club = club_seat_counts.has(players)
	club_room.visible = _club
	for layer in classic_layers:
		layer.visible = not _club
	trick.show_flourish = not _club
	if _hand_mask_type.is_empty():
		_hand_mask_type = hand_mask.theme_type_variation
	hand_frame.visible = not _club
	hand_mask.clip_children = CanvasItem.CLIP_CHILDREN_DISABLED if _club else CanvasItem.CLIP_CHILDREN_ONLY
	hand_mask.self_modulate.a = 0.0 if _club else 1.0
	hand.offset_left = 0.0 if _club else 34.0
	hand.offset_right = -hand.offset_left
	hand.offset_top = 0.0 if _club else 34.0
	hand.clear_button.position = Vector2(hand_area.size.x - 84, -8)
	if _club:
		hand.clear_button.offset_left = -72.0
		hand.clear_button.offset_right = -8.0
	else:
		hand.set_open_cards(Vector2.ZERO)
	hand_frame.theme_type_variation = club_hand_frame_type if _club else hand_frame_type
	hand_mask.theme_type_variation = club_hand_mask_type if _club else _hand_mask_type
	if _hand_frame_alpha < 0.0:
		_hand_frame_alpha = hand_frame.modulate.a
	hand_frame.modulate.a = club_hand_frame_alpha if _club else _hand_frame_alpha
	_log.info("interior", {"club": _club, "players": players})
	_place_seats.call_deferred()
	_fit_cloth.call_deferred()


func _queue_room() -> void:
	if _club and not _room_queued:
		_room_queued = true
		_place_room.call_deferred()


## The rail apex of the seats (seats layer coordinates) goes to the room in global coordinates; on a
## portrait screen the claim fan stands where the phone mock has it.
func _place_room() -> void:
	_room_queued = false
	if not _club or _rail.is_empty() or not is_inside_tree():
		return
	var origin := seats_layer.global_position
	var main: Rect2 = _rail.get("main", room_area.get_global_rect())
	club_room.apply(main, origin + (_rail["apex"] as Vector2), float(_rail["k"]), float(_rail["power"]))
	if _landscape():
		trick.set_fan_slot(Rect2(), 0.0)
		_picker_box = Rect2()
		_restore_deck()
	else:
		_place_board_club()


## Portrait club: the claim fan and the deck as on the phone mock. The deck keeps the mock's
## distance from the hand frame; the fan moves down by `fan_follow` of the
## extra board height. The hand and the bottom bar stand as on the other tables.
func _place_board_club() -> void:
	var lay := club_layout
	var k := _club_scale()
	var origin := _club_origin(k)
	var drop := hand_frame.global_position.y - (origin.y + lay.hand_top * k)
	var shift := Vector2(0.0, drop)
	var box := Rect2(origin + lay.fan_box.position * k + Vector2(0.0, maxf(0.0, drop) * lay.fan_follow) - trick.global_position, lay.fan_box.size * k)
	trick.set_fan_slot(box.intersection(Rect2(Vector2.ZERO, trick.size)), lay.fan_card_height * k)
	var pick := Rect2(origin + lay.picker_box.position * k + Vector2(0.0, maxf(0.0, drop) * lay.fan_follow) - trick.global_position, lay.picker_box.size * k)
	_picker_box = pick.intersection(Rect2(Vector2.ZERO, trick.size))
	_fit_picker()
	_place_deck_club(origin + lay.deck_bottom * k + shift, lay.deck_card_height * k)


## Deck of the phone mock: its stack scaled to `card_height`, its bottom middle on `bottom` (global px).
func _place_deck_club(bottom: Vector2, card_height: float) -> void:
	var deck := deck_stack.get_parent() as Control
	if _deck_home.is_empty():
		_deck_home = {"deck": _offsets(deck), "stack": _offsets(deck_stack), "scale": deck_stack.scale}
	var s := card_height / deck_stack.card_size.y
	var size := deck_stack.size * s
	deck.global_position = bottom - Vector2(size.x * 0.5, size.y)
	deck.size = size
	deck_stack.scale = Vector2.ONE * s
	deck_stack.position = deck_stack.pivot_offset * (s - 1.0)
	_place_deck_count()


func _restore_deck() -> void:
	if _deck_home.is_empty():
		return
	_set_offsets(deck_stack.get_parent() as Control, _deck_home["deck"])
	_set_offsets(deck_stack, _deck_home["stack"])
	deck_stack.scale = _deck_home["scale"]
	_deck_home = {}
	_place_deck_count.call_deferred()


## Deck count token on the middle of the deck's bottom edge (upright, whatever the deck's tilt);
## both tokens `count_token_share` of the deck card's width across.
func _place_deck_count() -> void:
	if not is_inside_tree():
		return
	var d := deck_stack.card_size.x * deck_stack.get_global_transform().get_scale().x * count_token_share
	deck_label.reset_size()
	deck_label.pivot_offset = deck_label.size * 0.5
	deck_label.scale = Vector2.ONE * d / maxf(1.0, deck_label.size.x)
	var parent := deck_label.get_parent() as Control
	var at := deck_stack.bottom_center_global()
	deck_label.position = parent.get_global_transform().affine_inverse() * at - deck_label.size * 0.5
	var token := Rect2(at - Vector2.ONE * d * 0.5, Vector2.ONE * d) if deck_label.visible else Rect2()
	if token.has_area():
		token.position = trick.get_global_transform().affine_inverse() * token.position
	trick.set_count_diameter(d, token)


static func _offsets(node: Control) -> Array[float]:
	return [node.offset_left, node.offset_top, node.offset_right, node.offset_bottom]


static func _set_offsets(node: Control, offsets: Array[float]) -> void:
	node.offset_left = offsets[0]
	node.offset_top = offsets[1]
	node.offset_right = offsets[2]
	node.offset_bottom = offsets[3]


## The hand takes the lower part of the cloth.
func _fit_cloth() -> void:
	var wide := _landscape()
	if _club and not wide:
		# The mock's frame height, but never below `hand_min`: the fan's cards take their size from it
		# (`HandFan.fit`) and must stay big enough to read and tap.
		hand_area.custom_minimum_size.y = clampf((club_layout.hand_bottom - club_layout.hand_top) * _club_scale(), hand_min, hand_max)
		_queue_room()
		return
	hand_area.custom_minimum_size.y = clampf(cloth.size.y * (hand_share_wide if wide else hand_share), hand_min_wide if wide else hand_min, hand_max)
	_queue_room()


## The opening picker sits centred high on the board, clear of the deck (Trick and Deck share the Board);
## on a club phone in its mock box.
func _fit_picker() -> void:
	if not picker.visible:
		return
	if _picker_box.has_area():
		picker.fit(_picker_box, 0.5)
	else:
		var deck := deck_stack.get_parent() as Control
		var area := Rect2(Vector2.ONE * picker_margin, trick.size - Vector2.ONE * picker_margin * 2.0)
		picker.fit(area, picker_valign, deck.get_rect())
	var grid := picker.size * picker.scale
	trick.check_light.material = null
	trick.check_light.size = grid * Vector2(1.55, 1.65)
	trick.check_light.position = picker.position + (grid - trick.check_light.size) * 0.5


func _landscape() -> bool:
	var screen := get_viewport().get_visible_rect().size
	return screen.x > screen.y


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
	var chosen := _selected.size()
	hand.set_selectable(_can_preselect())
	picker.visible = opening and not lesson
	picker.set_state(v.dead_ranks(), _claim, mine)
	# Keep the turn plate until the action is ready to submit.
	declare_button.visible = opening and mine and chosen > 0 and _claim >= 0
	declare_button.tooltip_text = _action_text("Объявить", _claim)
	declare_button.disabled = not mine or chosen == 0 or _claim < 0
	declare_badge.text = str(chosen)
	check_button.visible = false
	check_button.disabled = not mine
	transfer_button.visible = mine and replying and not mandatory and not lesson and chosen > 0
	transfer_button.tooltip_text = _action_text("Перевести", int(d.get("claim", -1)))
	transfer_button.disabled = not _can_select() or chosen == 0
	transfer_badge.text = str(chosen)
	back_button.visible = false
	var ready_to_play := (declare_button.visible and not declare_button.disabled) or (transfer_button.visible and not transfer_button.disabled)
	action_light.illuminate(0.64 if ready_to_play else 0.0)
	turn_plate.visible = not (declare_button.visible or transfer_button.visible)
	turn_plate.tooltip_text = _instruction(opening, replying and mine, mandatory or lesson)
	turn_plate.theme_type_variation = &"NoirBoardMine" if mine else &"NoirBoard"
	var invite_hand := _can_select() and chosen == 0
	hand.set_action_available(invite_hand)
	hand_turn_light.illuminate(FeltLight.CARD_POWER if invite_hand else 0.0)
	hand.modulate = Color(0.74, 0.76, 0.77) if _move_pending or (_can_check() and mandatory) else Color.WHITE
	trick.set_check_available(_can_check(), mandatory, mine and picker.visible and _claim < 0)
	# Only the player name may be shortened. The clock keeps its own space at every width.
	var show_actor := not _busy and not v.is_my_turn() and dphase in ["open", "reply"]
	turn_label.theme_type_variation = &"NoirTurnWait" if show_actor else &"NoirTurnLabel"
	turn_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS if show_actor else TextServer.OVERRUN_NO_TRIMMING
	turn_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL if show_actor else Control.SIZE_FILL
	_update_hint()
	if _busy:
		turn_label.text = "…"
	elif _move_pending:
		turn_label.text = "Отправляем…"
	elif dphase == "done" or v.phase() == "interlude":
		turn_label.text = "Раздача окончена"
	elif dphase == "reveal":
		turn_label.text = "Вскрытие"
	elif v.is_my_turn():
		turn_label.text = "Ваш ход"
	else:
		turn_label.text = "Ходит %s" % v.seat_name(v.actor())
	_set_wait_indicator(_move_pending and not _busy)
	_update_timer()
	# The opening picker occupies the packet's place; the bottom bar never changes height.
	_show_picker(opening and not lesson)
	_fit_picker()


## The rank picker stands in the packet's place: one shows, the other hides, always together
## (cards landing after an opening move need the packet back before the next render).
func _show_picker(on: bool) -> void:
	picker.visible = on
	trick.backs.get_parent().visible = not on


## «Объявить: две дамы» — the button says what goes on the table; just the verb until cards
## (and, when opening, a rank) are chosen.
func _action_text(verb: String, rank: int) -> String:
	if _selected.is_empty() or rank < 0:
		return verb
	return "%s: %s" % [verb, Cards.claim_text(rank, _selected.size()).to_lower()]


## One line over the packet: what to do now, in the words of the table.
func _instruction(opening: bool, replying: bool, check_only: bool) -> String:
	if _move_pending and not _busy:
		return "Ждём подтверждения хода"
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
	sfx.play(sfx.cues.hint)
	_hints.mark_seen(id)
	_log.info("hint", {"id": id})


func _set_wait_indicator(waiting: bool) -> void:
	if _wait_pulse != null and _wait_pulse.is_valid():
		if waiting:
			return
		_wait_pulse.kill()
	_wait_pulse = null
	turn_hourglass.modulate.a = 1.0
	if waiting:
		_wait_pulse = create_tween().set_loops().set_trans(Tween.TRANS_SINE)
		_wait_pulse.tween_property(turn_hourglass, "modulate:a", wait_pulse_alpha, wait_pulse_sec)
		_wait_pulse.tween_property(turn_hourglass, "modulate:a", 1.0, wait_pulse_sec)


func _update_timer() -> void:
	var timed := _turn_total > 0.0 and not _busy and not _move_pending and _view.deal_phase() in ["open", "reply"]
	# The bottom glow belongs to our turn; opponents keep the timer on their portrait.
	turn_glow.visible = _my_turn()
	turn_seconds.visible = timed
	var seconds := int(ceilf(minf(_turn_left, _turn_total)))
	var suffix := "  · %d с" % seconds if timed else ""
	if transfer_button.visible:
		transfer_button.text = "Перевести" + suffix
	if declare_button.visible:
		declare_button.text = "Объявить" + suffix
	if not timed or not turn_glow.visible:
		turn_glow.ratio = 1.0
		turn_glow.stop_pulse()
	if not timed:
		return
	if turn_glow.visible:
		turn_glow.start_pulse()
	turn_seconds.text = ("· %d с" if _view.is_my_turn() else "%d с") % seconds
	turn_glow.ratio = _turn_left / _turn_total
	if turn_glow.visible:
		sfx.time_left(seconds)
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
	sfx.play(sfx.cues.card_picked)
	_checking = false
	_move_pending = true
	_render_controls()
	match_events.ev_intent.emit(MatchOps.CHECK, {"index": index})


func _submit_play() -> void:
	if not _can_select() or _selected.is_empty():
		return
	var opening := _view.deal_phase() == "open"
	if opening and _claim < 0:
		return
	var rank := _claim if opening else int(_view.deal().get("claim", -1))
	_log.info("play", {"open": opening, "count": _selected.size()})
	var cards := _selected.duplicate()
	_move_pending = true
	_selected.clear()
	_claim = -1
	_render_controls()
	match_events.ev_intent.emit(MatchOps.PLAY, {"cards": cards, "rank": rank})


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


## `entrance`: the deck has just been shuffled on an empty table (`_deal_entrance`).
func _animate(events: Array, entrance: bool = false) -> void:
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
			"deal":
				if not entrance:
					sfx.play(sfx.cues.shuffle)
			"play":
				await _animate_play(e, seat, count)
				if _hand_emptied(seat):
					await _animate_last_cards(seat, _next_turn(events, index))
			"reveal":
				_status("%s · проверка одной карты" % _view.seat_name(seat))
				await motion.fly(_place_of(seat), trick.center_global(), "?", t)
				await _animate_verdict(e)
			"collect":
				await _animate_collect(e, seat, count)
			"draw":
				await _animate_draw(e, seat, count)
			"four":
				await _animate_four(e, seat, index + 1 < events.size() and str(events[index + 1].get("t", "")) == "four")
			"out":
				await _animate_out(seat)
			"turn":
				var to := int(e.get("to", -1))
				_status("Ваш ход" if to == _view.me() else "Ходит %s" % _view.seat_name(to))
				var from := trick.center_global() if seat < 0 else _place_of(seat)
				await motion.fly(from, _place_of(to), "•", t)
				if to == _view.me() and to >= 0 and is_inside_tree():
					sfx.play(sfx.cues.my_turn)
	await _land_all()
	_status("")


func _land_all() -> void:
	for tween in _in_air:
		if tween != null and tween.is_valid() and tween.is_running():
			await tween.finished
	_in_air.clear()


## Own cards leave the hand; an opponent's leave the top of their stack.
func _animate_play(e: Dictionary, seat: int, count: int) -> void:
	_status("%s → стопка · %d" % [_view.seat_name(seat), count])
	var mine := seat == _view.me() and seat >= 0
	var sources: Array = []
	if mine:
		var played := _ints(e.get("cards", []))
		sources = hand.take_flight_sources(played)
		for c in played:
			_shown_hand.erase(c)
	_show_picker(false)
	var outgoing := trick.outgoing_packet()
	var stored_count := int(trick.pile_view.card_count) + trick.packet_count
	var targets := trick.prepare_landing(count, int(e.get("rank", _view.deal().get("claim", -1))))
	if sources.is_empty():
		sources = _stack_sources(seat, count, targets.size())
	# Start at once: the old packet has just left the cloth and the flights follow the landing
	# controls live (`TableMotion._pose`), so a frame's wait would only show an empty cloth.
	await motion.fly_packet(sources, targets, outgoing, trick.pile_view, stored_count, trick.stack_layer)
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
	_status("Стопка → %s · %d" % [_view.seat_name(seat), count])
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
	if count >= big_pile:
		sfx.play(sfx.cues.avalanche)
	var tween := motion.fly_cards(flights, motion.collect_sec, motion.collect_lift_px, motion.COLLECT_OWN if mine else motion.COLLECT)
	if tween != null:
		await tween.finished
	if not is_inside_tree():
		return
	trick.pile_view.card_count = 0
	if count >= big_pile:
		var receiver: Control = hand.fan if node == null else node
		motion.shake(receiver)
		sfx.play(sfx.cues.avalanche_landed)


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
	flight["turn"] = pile.rest_turn
	flight["depart"] = func() -> void: pile.card_count -= share


## Deck → player, one card after another. The next player's cards leave as soon as these are off
## the deck, so a deal flows round the table.
func _animate_draw(e: Dictionary, seat: int, count: int) -> void:
	_status("Колода → %s · +%d" % [_view.seat_name(seat), count])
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
	var tween := motion.fly_cards(flights, motion.deal_sec, motion.deal_lift_px, motion.DRAW_OWN if mine else motion.DRAW)
	if tween == null:
		return
	_in_air.append(tween)
	await get_tree().create_timer(flights.size() * gap).timeout


## «Четвёрка»: everybody sees it full screen; the cards fold and leave towards their rank.
func _animate_four(e: Dictionary, seat: int, more: bool = false) -> void:
	var rank := int(e.get("rank", 0))
	# The rank strip slides out under the title; the four leaves the game towards its rank there.
	await _show_burn(true)
	if not is_inside_tree():
		return
	_status("%s · четвёрка %s · −1" % [_view.seat_name(seat), Cards.plural(rank)])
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
	sfx.play(sfx.cues.four_stored)
	if not more:
		await get_tree().create_timer(burn_hold_sec).timeout
		if not is_inside_tree():
			return
		await _show_burn(false)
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
	_status("%s · %s" % [_view.seat_name(claimant), "правда" if truth else "блеф"])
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
	_status("%s · последние карты" % _view.seat_name(seat))
	_log.info("last_cards", {"seat": seat, "next": next})
	trick.alarm_packet()
	sfx.play(sfx.cues.last_cards)
	var who := "Ваша рука пуста" if mine else "%s · рука пуста" % _view.seat_name(seat)
	var note := "Ваш ход — только проверка" if next >= 0 and next == _view.me() else "Следующий ход — только проверка"
	await table_news.play("Последние карты!", who, note, last_cards_color, trick.packet_rect_global(), _place_of(seat))
	_offer_hint("last_cards")


## «Без карт!»: the player leaves the deal; their seat greys out once the stamp lifts.
func _animate_out(seat: int) -> void:
	var mine := seat == _view.me() and seat >= 0
	var node: TableSeat = _seat_nodes.get(seat)
	var minus := _shown_minus if mine else (node.minus_shown() if node != null else 0)
	_status("%s · выход из раздачи" % _view.seat_name(seat))
	_log.info("out", {"seat": seat, "minus": minus})
	var who := "Вы выходите из раздачи" if mine else "%s выходит из раздачи" % _view.seat_name(seat)
	sfx.play(sfx.cues.player_out)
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
	deck_label.text = str(_shown_deck)
	deck_label.visible = _shown_deck > 0
	_place_deck_count.call_deferred()
	_queue_room()


func _show_own_counts(cards: int, minus: int) -> void:
	var me := _view.seat(_view.me())
	if _view.me() < 0 or not bool(me.get("alive", true)):
		return
	hand_head_label.text = str(cards)
	hand_head_label.tooltip_text = "На руках · %d" % cards
	_show_own_minus(minus)


## Every face-down card of the match shows the picked deck's back.
func _apply_deck_back() -> void:
	if _deck_back == null:
		return
	deck_stack.back_texture = _deck_back
	trick.pile_view.stack.back_texture = _deck_back
	trick.back_texture = _deck_back
	motion.back_texture = _deck_back
	four_burst.back_texture = _deck_back


func _show_own_minus(minus: int) -> void:
	own_minus_badge.visible = minus > 0
	own_minus_label.text = "−%d" % minus


## Event line over the cloth: shown while it has something to say.
func _status(text: String) -> void:
	motion_status.text = text
	status_panel.visible = show_status_line and not text.is_empty()


## The rank strip under the title: slides out for a collected four and hides again.
func _show_burn(on: bool) -> void:
	if burn_strip.visible == on:
		return
	burn_strip.visible = true
	var tween := create_tween()
	tween.tween_property(burn_strip, "modulate:a", 1.0 if on else 0.0, burn_fade_sec).from(0.0 if on else 1.0)
	await tween.finished
	burn_strip.visible = on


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
		_status("Вы: %s" % (text if not text.is_empty() else "реакция"))
		_own_reaction_until = Time.get_ticks_msec() / 1000.0 + own_reaction_sec
		return
	var node: TableSeat = _seat_nodes.get(seat)
	if node != null:
		node.show_reaction(text, icon)
		sfx.play(sfx.cues.reaction)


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
	var is_ready := bool(v.seat(v.me()).get("ready", false))
	var deal_no := int(v.data.get("deal_no", 0))
	var primary := "Следующая раздача"
	if not alive:
		primary = "Наблюдать за следующей раздачей"
	elif is_ready or _round_ready_sent == deal_no:
		primary = "Ждём остальных…"
	round_dialog.open_dialog(_round_title(), "Все 13 номиналов собраны. Выбывают все, у кого больше всего минусов.", primary, "На главную" if not alive else "")
	round_dialog.primary_button.disabled = alive and (is_ready or _round_ready_sent == deal_no)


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
