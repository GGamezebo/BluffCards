extends IScene

## Game table (concept/design «Игровой стол», «Новый круг», «Перевод», «Выбор карты», «Вскрытие»,
## «Добор и четвёрки», «Итог раздачи», «Наблюдение», «Вылет», «Реакции», «Карточка соперника»,
## «Переподключение», «Игрок отошёл», «Выход из партии»). Pure view of the server's table view
## plus local choices (selected cards, claim, picking a card). Moves go out as MatchEvents intents.
## Server events play as flights first; the new view replaces the old one when they land.

const FeltLight = preload("res://src/game/scenes/table/felt_light.gd")
const PenaltyLight = preload("res://src/game/scenes/table/penalty_light.gd")
## Cloths of the season pass: reward id → colour of the felt.
const CLOTHS := {"cloth:blue": Color("183b69"), "cloth:wine": Color("672638")}
## Button of a player who has nothing left to lose here: the result waits in «Игры».
const LEAVE_FREE := "Выйти, результат позже"

@export var table_view: TableView
@export var music_events: RootEvents = preload("res://src/game/scenes/app_root/root_events.tres")
@export var match_events: MatchEvents
@export var online_events: OnlineEvents
## Whose rewards open the locked reactions (`profile.owns`).
@export var profile: PlayerProfile
@export var reaction_set: ReactionSet
## How often the player uses each reaction (on the device): «Частые» of the sheet and the side panel.
@export var reaction_usage: ReactionUsage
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
## Players who did not reach the final of a tournament, small on the free cloth.
@export var bench: Bench
@export var seats_layer: Control
## The club table behind every game (dark backdrop, one brown rail, teal felt); tables have 4 or 6 seats.
@export var club_room: ClubRoom
## Area between the side panels: the club room centres its window and table on it.
@export var room_area: Control
## Hidden box over the hand: the phone layout measures the deck and the fan from its top.
@export var hand_frame: Control
## Board with the deck, the packet and the hand (`hand_area` takes its lower part).
@export var cloth: Control
@export var hand_area: Control
## Soft light behind the hand, visible only while playing cards is available.
@export var hand_turn_light: FeltLight
## Deck count: a round token (`NoirCountToken`) on the middle of the deck's bottom edge.
@export var deck_label: Label
@export var deck_stack: CardStack
## Soft white light around the deck while it refills the hands after a check.
@export var deck_light: FeltLight
## Brightness of that light and how long it stays after the last refill flight lifts off.
@export_range(0.0, 1.0) var deck_light_power: float = 0.3
@export var deck_light_sec: float = 0.45
## The own exit from the deal: the own count brightens warmly for this long (the watch dialog follows it).
@export var own_exit_accent_sec: float = 0.5
@export var own_exit_accent: Color = Color(1.22, 1.14, 0.92)
## Both count tokens (deck, pile) are this share of the deck card's width across (on a club phone,
## of a `ClubLayout.count_card_height` deck card's: a smaller deck keeps them as big).
@export_range(0.2, 0.8) var count_token_share: float = 0.4
@export var trick: TrickView
## Own cards and minuses in the bottom bar (`own_plate` holds both: a four's spotlight finds it).
@export var own_plate: Control
@export var hand_head_label: Label
## Light behind the own card counter: lit when the local player takes a pile (`PenaltyLight`).
@export var own_penalty_light: PenaltyLight
@export var own_minus_badge: Control
@export var own_minus_label: Label
## Own «Бонусы мастерства»: the flash of a new one and their sum so far on the own plate (not paid yet).
@export var award_fx: AwardFx
@export var own_bonus_badge: Control
@export var own_bonus_label: Label
## Centre of the bottom bar: whose turn and the timer. It gives way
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
@export var history_scroll: ScrollContainer
## «Частые» in the side panel of wide screens, and its «Все реакции».
@export var quick_side: QuickReactions
@export var all_reactions_button: Button
@export var motion: TableMotion
@export var four_burst: FourBurst
## Reactions on the table for every seat: emotions, the own phrase bubble, throws.
@export var reaction_fx: ReactionFx
@export var reactions_sheet: ReactionsSheet
## Aiming a throw at a portrait.
@export var reaction_aim: ReactionAim
## Sounds of the table: its parts report their moments, the table leads them here.
@export var sfx: TableSfx

@export_group("Dialogs")
@export var menu_dialog: ModalDialog
@export var menu_history: Button
@export var menu_reactions: Button
@export var menu_leave: Button
@export var history_dialog: ModalDialog
## Caption of the first mission over the cloth.
@export var lesson_cue: LessonCue
## Help of the first two real games: hint clouds with a flare of the light, Masha's plates.
@export var first_games: FirstGames
@export var history_list: VBoxContainer
## Card of the player whose portrait was tapped.
@export var club_card: ClubCard
@export var leave_dialog: ModalDialog
@export var away_dialog: ModalDialog
@export var offline_dialog: ModalDialog
@export var watch_dialog: ModalDialog
@export var round_dialog: ModalDialog
@export var round_list: VBoxContainer
## Sound settings: the gear left of the title plate, mirrored to «…». The match, its events and the
## turn timer go on while the dialog is open.
@export var settings_button: SettingsButton
@export var settings_dialog: SettingsDialog

@export_group("Templates")
## An opponent: round portrait, nameplate, cards and minuses (`round_seat.tscn`).
@export var seat_scene: PackedScene
@export var line_scene: PackedScene
@export var note_scene: PackedScene

@export_group("Tuning")
## Room over a portrait for the claim bubble.
@export var seat_top_room: float = 52.0
## Hand height on a phone: the mock's, clamped so the rows of a deep hand stay readable.
@export var hand_min: float = 300.0
@export var hand_max: float = 470.0
## Landscape screens (PC, web) are short: the hand takes this share of the board, clamped.
@export_range(0.2, 0.6) var hand_share_wide: float = 0.34
@export var hand_min_wide: float = 230.0
## PC (a wide screen that is not a phone on its side): the hand lies whole over a lower bottom bar. Its
## share of the cloth, the height of the bar and of its plates, the gap between the hand and the bar.
@export_range(0.2, 0.6) var hand_share_pc: float = 0.4
@export var bar_height_pc: float = 100.0
@export var bar_plate_pc: float = 90.0
@export var bar_gap_pc: float = 4.0
## Room the opening rank picker keeps from the board edges.
@export var picker_margin: float = 12.0
## Where the picker sits down the board: 0 top … 0.5 middle (the deck lies low left).
@export_range(0.0, 1.0) var picker_valign: float = 0.0
## The rank strip stays this long after the last four of a batch lands, then fades.
@export var burn_hold_sec: float = 0.8
@export var burn_fade_sec: float = 0.25
## A pile at least this big shakes the felt when taken.
@export var big_pile: int = 10
## The opened card lies in sight this long before the pile moves: time to compare it with the claim.
@export var verdict_hold_sec: float = 1.0
## The local player's «face» for emotions: a square this big over the own plate, this far above it.
@export var reaction_face_px: float = 120.0
@export var reaction_face_gap: float = 10.0
## A reaction bubble that would cover a neighbour's claim rises above it, this far clear of it.
@export var bubble_lane_gap: float = 6.0
## Own bonus flash: at most this share of the hand's frame high. It stands in the middle of the free cloth
## between the pile and the hand, smaller where there is less of it.
@export_range(0.1, 1.0) var award_room: float = 0.4
## Landscape: how far the flash stands from the middle of the board to its right edge.
@export_range(0.0, 1.0) var award_side_wide: float = 0.68

## The bench of a final: its distance from the right edge of a phone.
@export var bench_edge: float = 2.0

@export_group("Club room")
## Phone portrait: every seat, the board, the hand and the bar where the mocks have them (mock px).
@export var club_layout: ClubLayout
## Landscape: the widest seat (px; the seats keep the phone proportions of `club_layout`).
@export var club_seat_width_wide_3: float = 176.0
@export var club_seat_width_wide_5: float = 150.0
## Landscape: gap between the lowest plates (or the rail's lower edge) and the top of the cloth.
@export var club_rail_gap: float = 6.0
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
var _finish_requested := false
var _finish_fade: Tween
var _hand_replay_busy: bool = false
var _away: bool = false
var _return_pending: bool = false
var _move_pending: bool = false
var _pending_pick := -1
var _wait_seconds := 0.0
const SLOW_REPLY_SEC := 3.0
var _wait_pulse: Tween
const REVEAL_TEXT := "Вскрытие"
## Seconds the old plate caption takes to fade when the turn passes.
@export var turn_label_fade_sec: float = 0.14
@export_group("Lesson")
## A checker's doubt stays over the portrait this long before a card is opened.
@export var doubt_sec: float = 1.3
@export_group("First games")
## A hint makes the light under its cards this bright (0.34 is the usual one).
@export_range(0.0, 1.0) var hint_flare: float = 1.0
@export_group("")
## Plate text while cards fly: kept for an opponent's turn, empty for ours, «Вскрытие» during a check.
var _busy_text := ""
var _turn_fade: Tween
var _selected: Array[int] = []
var _claim: int = -1
var _checking: bool = false
var _turn_key: String = ""
var _selection_round: String = ""
## Sizes of the phone's bottom bar from the scene, kept while the PC ones are on.
var _bar_home: Dictionary = {}
var _turn_left: float = 0.0
var _turn_total: float = 0.0
var _seat_nodes: Dictionary = {}
## Seats that do not play the final of a tournament (own one too), and the deal it was settled for.
var _benched: Array[int] = []
var _bench_deal: int = -1
var _lanes_queued: bool = false
var _muted: Array[String] = []
var _sent: Array[float] = []
## The throw being aimed.
var _aim_id: int = -1
var _reaction_user: String = ""
## Whose club card is open: seat and user id ("" = no card).
var _card_seat: int = -1
var _card_id: String = ""
## What the server said about the players of this table (user id → `ClubCard` relation), and the friend
## requests on their way.
var _relations: Dictionary[String, String] = {}
var _asking: Dictionary[String, bool] = {}
## The only question about a player's relation whose answer still counts (user id → its number): a newer
## opening, a friend request or its answer makes the earlier ones stale.
var _relation_ask: Dictionary[String, int] = {}
var _relation_asks: int = 0
var _watch_seen_deal: int = -1
var _place_seen_deal: int = -1
var _round_ready_sent: int = -1
var _next_left: float = 0.0
## Words of whoever takes the pile, said when the opened card shows its face (lesson only).
var _verdict_line: String = ""
var _eliminated_shown: bool = false
## Event replay: what the table shows while cards are in the air (the view lands afterwards).
var _shown_hand: Array[int] = []
var _shown_cards: int = 0
var _shown_minus: int = 0
## The last bonus event played: game id and number, so none flashes twice.
var _award_seen: Array = ["", 0]
var _award_game: String = ""
## Top of the hand's cards on screen (global), 0 = no cards yet.
var _hand_top: float = 0.0
var _shown_deck: int = 0
## Seat of the four in the air: its minus counts once the «−1» lands (`FourBurst.ev_penalty`).
var _four_seat: int = -1
var _four_rank: int = -1
var _four_sources: Array = []
## The penalty light on the receiver of a taken pile, while it burns (`_shine_penalty`).
var _penalty_light: PenaltyLight
var _own_count_tween: Tween
## Ranks closed by fours as the table shows them (the strip closes a rank when its four lands).
var _shown_dead: Dictionary = {}
var _in_air: Array[Tween] = []
## Fours of this batch for Masha's plate: whose, as `mine` → rank. Only if the game goes on.
var _burned: Dictionary = {}
var _game_goes_on: bool = false
## Seconds since the table opened, and when Masha's plate last held the server's moves (from, to).
var _clock: float = 0.0
var _held := Vector2.ZERO
var _deck_back: Texture2D
## The first view laid the room out (opponents' seats, «×» of the hand).
var _room_open: bool = false
var _room_queued: bool = false
## Club seats: top middle of the rail in seats layer coordinates (`apex`), plate scale (`k`).
var _rail: Dictionary = {}
## The deck's own layout from the scene (offsets of the deck and its stack; stack scale), put back
## when the club phone layout gives way.
var _deck_home: Dictionary = {}
## Count tokens across = the deck card's width × share × this (club phone: count card / deck card).
var _count_scale: float = 1.0
## Refill light of the deck: each lift-off re-arms its fade (`_glow_deck`).
var _deck_glow: int = 0
## Club phone layout: the rank picker's box on the board (trick space); empty = the whole board.
var _picker_box := Rect2()
func initialize(data: Dictionary) -> void:
	_log = LogChannel.new("table", log_settings)
	_room_open = false
	_bench_deal = -1
	_deck_back = deck_backs.pick() if deck_backs != null else null
	match profile.equipped("back"):
		"back:deco": _deck_back = preload("res://assets/art/noir/backs/art_deco.png")
		"back:casino": _deck_back = preload("res://assets/art/noir/backs/casino.png")
	if profile.equipped("effect") == "effect:gold":
		var shine := create_tween()
		shine.tween_property(club_room.rail_glint, "modulate", Color(2.0, 1.65, 0.7), 0.32)
		shine.tween_property(club_room.rail_glint, "modulate", Color.WHITE, 0.65)
	_apply_deck_back()
	if data.get("demo", false):
		table_view.set_view(demo_view.data.duplicate(true))
	_listener.add(match_events.ev_view, _on_view)
	_listener.add(match_events.ev_finish_table, _finish_when_idle)
	_listener.add(match_events.ev_reaction, _on_reaction)
	_listener.add(match_events.ev_error, _on_error)
	_listener.add(match_events.ev_connection, _on_connection)
	_listener.add(menu_button.pressed, _open_menu)
	_listener.add(settings_button.pressed, func() -> void:
		settings_dialog.open_settings()
		_log.info("settings_open", settings_dialog.levels_summary()))
	_listener.add(settings_dialog.ev_closed, func() -> void: _log.info("settings_close", settings_dialog.levels_summary()))
	_listener.add(settings_dialog.language.changed, func() -> void:
		_log.info("language", {"code": settings_dialog.language.current()})
		_render())
	_listener.add(menu_history.pressed, _open_history)
	_listener.add(menu_reactions.pressed, _open_reactions)
	_listener.add(menu_leave.pressed, _open_leave)
	_listener.add(reactions_button.pressed, _open_reactions)
	_listener.add(picker.ev_rank_pressed, func(rank: int) -> void:
		_claim = rank
		_render()
	)
	_listener.add(hand.ev_fan_fitted, hand_turn_light.fit_cards)
	_listener.add(hand.ev_fan_fitted, func(bounds: Rect2, _height: float) -> void: _hand_top = bounds.position.y)
	_listener.add(hand.ev_selection_changed, func(sel: Array) -> void:
		_selected.assign(sel)
		_render_controls()
	)
	_listener.add(trick.ev_pick, _on_pick)
	_listener.add(bench.ev_seat_pressed, _open_player)
	_listener.add(lesson_cue.ev_step, _render_controls)
	_listener.add(first_games.ev_step, _render_controls)
	_listener.add(first_games.ev_silent, _render_controls)
	_listener.add(trick.ev_card_size_changed, hand.set_open_cards)
	_connect_sounds()
	_listener.add(check_button.pressed, _on_check_pressed)
	_listener.add(transfer_button.pressed, _submit_play)
	_listener.add(declare_button.pressed, _submit_play)
	_listener.add(back_button.pressed, func() -> void:
		_checking = false
		_render()
	)
	_listener.add(reactions_sheet.ev_react, _send_reaction.bind(-1))
	_listener.add(reactions_sheet.ev_aim, _start_aim)
	_listener.add(reaction_aim.ev_aimed, func(seat: int) -> void: _send_reaction("throw", _aim_id, seat))
	_listener.add(reaction_aim.ev_cancelled, func() -> void: _log.info("aim_cancel", {"id": _aim_id}))
	_listener.add(quick_side.ev_pick, _on_quick_pick)
	_listener.add(all_reactions_button.pressed, _open_reactions)
	_listener.add(reaction_fx.ev_throw_hit, _on_throw_hit)
	_fill_quick_side()
	_listener.add(club_card.ev_reactions, _toggle_mute)
	_listener.add(club_card.ev_friend, _add_friend)
	_listener.add(club_card.ev_report, func(reason: String, block: bool) -> void:
		var s := _view.seat(_card_seat)
		online_events.ev_report.emit(_card_id, reason, block, {"name": s.get("name", ""), "avatar": s.get("avatar", 0)}))
	_listener.add(club_card.ev_closed, func() -> void: _card_id = "")
	# Masha's plates never cover an open card: they wait for it to close.
	_listener.add(club_card.visibility_changed, func() -> void: first_games.hold(club_card.visible))
	_listener.add(profile.changed, _fill_quick_side)
	_listener.add(online_events.ev_relation, _on_relation)
	_listener.add(online_events.ev_friend_answer, _on_friend_answer)
	_listener.add(leave_dialog.ev_primary, leave_dialog.close)
	_listener.add(leave_dialog.ev_secondary, _leave_table)
	_listener.add(away_dialog.ev_primary, _return_to_table)
	_listener.add(watch_dialog.ev_primary, watch_dialog.close)
	_listener.add(watch_dialog.ev_secondary, _leave_table)
	_listener.add(round_dialog.ev_primary, _on_round_primary)
	_listener.add(round_dialog.ev_secondary, _leave_table)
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
	_apply(table_view.data)
	if not table_view.entrance_events.is_empty():
		var entrance := table_view.entrance_events.duplicate(true)
		table_view.entrance_events.clear()
		_deal_entrance(entrance)
	else:
		_pump()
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
	_listener.add(trick.ev_card_drawn, sfx.play.bind(cues.card_hovered))
	_listener.add(trick.ev_card_flipped, sfx.play.bind(cues.card_flipped))
	_listener.add(trick.ev_face_showing, _shine_penalty)
	_listener.add(trick.ev_verdict, sfx.verdict)
	_listener.add(four_burst.ev_card_departed, _leave_for_four)
	_listener.add(four_burst.ev_card_gathered, func(i: int) -> void: sfx.play(cues.four_gathered, i))
	_listener.add(four_burst.ev_opened, sfx.play.bind(cues.four_news))
	_listener.add(four_burst.ev_folded, sfx.play.bind(cues.four_folded))
	_listener.add(four_burst.ev_left, sfx.play.bind(cues.four_left))
	_listener.add(four_burst.ev_stored, _close_four_rank)
	_listener.add(four_burst.ev_penalty, _count_four_minus)
	_listener.add(award_fx.ev_shown, sfx.play.bind(cues.award))
	_listener.add(award_fx.ev_chip_landed, _on_award_chip)
	_listener.add(award_fx.ev_done, _show_own_bonus)
	_listener.add(first_games.ev_spoke, sfx.play.bind(cues.plate_shown))
	_listener.add(reaction_fx.ev_throw_left, func(_id: int) -> void: sfx.play(cues.throw_launch))
	_listener.add(reaction_fx.ev_throw_hit, func(id: int, _target: int) -> void:
		sfx.play(cues.throw_hits[id] if id >= 0 and id < cues.throw_hits.size() else cues.reaction))
	_listener.add(reaction_fx.ev_emoji_popped, sfx.play.bind(cues.reaction))
	_listener.add(reaction_fx.ev_said, sfx.play.bind(cues.reaction))


func _cup_intro() -> void:
	var icon := %CupIntro as TextureRect
	icon.texture = CupShelf.trophy(table_view.fee())
	icon.visible = true
	icon.modulate.a = 1.0
	var tween := create_tween()
	tween.tween_property(icon, "scale", Vector2.ONE, 0.24).from(Vector2.ONE * 0.62).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tween.tween_property(icon, "modulate:a", 0.0, 0.25).set_delay(0.25)
	tween.tween_callback(icon.hide)
	sfx.play(sfx.cues.plate_shown)


func _deal_entrance(events: Array) -> void:
	if table_view.mode() == "series" and table_view.kind() == "public":
		_cup_intro()
	_busy = true
	_busy_text = ""
	_render_controls()
	_game_goes_on = true
	# Masha talks about the clock over the deal, so nobody waits for her.
	first_games.tell_time(int(table_view.data.get("timer", 0)))
	# The dealt view is already on screen: rewind to an empty table, shuffle, deal it out.
	_begin_replay(events, table_view.data)
	sfx.play(sfx.cues.shuffle)
	await deck_stack.shuffle()
	if not is_inside_tree():
		return
	await _animate(events, true)
	if not is_inside_tree():
		return
	await _hear_masha_out()
	_busy = false
	_render()
	_pump()


func deinit() -> void:
	music_events.ev_music_leave.emit()
	_cancel_turn_fade()
	_cancel_finish()
	_stop_penalty()
	award_fx.stop()
	_set_wait_indicator(false)
	_listener.deinit()
	_queue.clear()
	_card_id = ""
	club_card.hide()
	super.deinit()


func _exit_tree() -> void:
	# During application shutdown tree exit precedes the HFSM registry's deinit.
	_listener.deinit()


func _default_data() -> Dictionary:
	return {"demo": true}

func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		if _dialog_open():
			get_viewport().set_input_as_handled()
			return
		_open_menu()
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
	_clock += delta
	if _move_pending and not _busy and _wait_seconds < SLOW_REPLY_SEC:
		_wait_seconds += delta
		if _wait_seconds >= SLOW_REPLY_SEC:
			turn_label.text = "Ждём ответа…"
	if _turn_total > 0.0:
		_turn_left = maxf(0.0, _turn_left - delta)
		_update_timer()
	if _next_left > 0.0:
		_next_left = maxf(0.0, _next_left - delta)
		if round_dialog.visible:
			round_dialog.title_label.text = _round_title()


# ------------------------------------------------------------------ server updates

func _on_view(view: Dictionary, events: Array) -> void:
	if str(view.get("phase", "")) != "finished":
		_cancel_finish()
	# Presence confirmations must not wait behind card animations.
	_sync_presence(view)
	_queue.append({"view": view, "events": events, "at": _clock})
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
			_busy_text = "" if _move_pending or _view.is_my_turn() else _label_for(_view)
			_game_goes_on = str(item["view"].get("phase", "")) == "playing"
			_begin_replay(events, item["view"])
			_award_game = str(item["view"].get("game", ""))
			_render_controls()
			await _animate(events)
			_busy = false
			if not is_inside_tree():
				return
		_apply(item["view"], maxf(0.0, _held.y - maxf(_held.x, item["at"])))
	match_events.ev_table_idle.emit()
	if _finish_requested:
		_finish_when_idle()


func _finish_when_idle() -> void:
	club_card.close()
	_finish_requested = true
	if _busy or _finish_fade != null:
		return
	_finish_fade = create_tween()
	# Let the final seat glint settle, then dim the cloth into the result's dark background.
	_finish_fade.tween_interval(0.32)
	_finish_fade.tween_property(self, "modulate", Color(0.14, 0.18, 0.18), 0.24).set_trans(Tween.TRANS_SINE)
	_finish_fade.tween_callback(match_events.ev_table_finished.emit)


func _cancel_finish() -> void:
	_finish_requested = false
	if _finish_fade != null:
		_finish_fade.kill()
		_finish_fade = null
		set("modulate", Color.WHITE)


func _has_motion(events: Array) -> bool:
	for e in events:
		if str(e.get("t", "")) in ["play", "reveal", "collect", "draw", "four", "out", "turn", "award"]:
			return true
	return false


## Waits until Masha's plate is gone; the moves that came meanwhile play after it, their clock runs on.
func _hear_masha_out() -> void:
	if first_games.is_talking():
		var since := _clock
		await first_games.ev_silent
		_held = Vector2(since, _clock)


## `late` = seconds this view has waited for Masha's plate: the turn's clock has run meanwhile.
func _apply(view: Dictionary, late: float = 0.0) -> void:
	_pending_pick = -1
	_move_pending = false
	_view.set_view(view)
	var watching := not _view.is_in_game() or bool(_view.seat(_view.me()).get("out", false))
	var playing := _view.phase() == "playing"
	music_events.ev_music_table.emit(_view.hand().size() if playing else -1, watching)
	if not _room_open and not _view.is_empty():
		_open_room()
	var d := _view.deal()
	var selection_round := "%d:%d" % [int(view.get("deal_no", 0)), int(d.get("round", 0))]
	if selection_round != _selection_round:
		_selection_round = selection_round
		_selected.clear()
	else:
		_selected = _selected.filter(func(card: int) -> bool: return _view.hand().has(card))
	var key := "%d:%d:%s:%d:%d" % [int(view.get("deal_no", 0)), int(d.get("round", 0)), str(d.get("phase", "")), int(d.get("actor", -1)), int(d.get("packet", 0))]
	if key != _turn_key:
		# The reveal snapshot may arrive separately from the collection.
		if d.get("phase") != "reveal":
			_stop_penalty()
		_turn_key = key
		_claim = -1
		_checking = false
		# My move has come: nothing may cover the cards. A card opened during it stays.
		if _view.is_my_turn():
			club_card.close()
	_refresh_card()
	first_games.set_view(view)
	# BACK can restart the same player's timer without changing the turn key.
	_turn_total = float(d.get("turn_total", 0))
	_turn_left = maxf(0.0, float(d.get("turn_left", 0)) - late)
	_render()


# ------------------------------------------------------------------ render

## Colours of the room by the game on screen: an equipped cloth first, then the hall of a paid
## tournament; every other game gets the room's own colours back.
func _dress_room(v: TableView) -> void:
	var tournament := v.is_cup()
	var hall := -1
	if tournament:
		var fees := profile.fees.duplicate()
		fees.sort()
		hall = fees.find(v.fee())
	club_room.dress(hall, CLOTHS.get(profile.equipped("cloth"), Color.TRANSPARENT))
	club_room.modulate = Color(1.16, 1.04, 0.89) if v.is_cup_final() else Color.WHITE


func _render() -> void:
	var v := _view
	# While cards fly the replay owns the visuals; the view lands when they do.
	if v.is_empty() or _busy:
		return
	var d := v.deal()
	var deal_no := int(v.data.get("deal_no", 0))
	_settle_bench(v)
	title_label.text = "%s - %s" % [v.title(), Cards.players_word(v.seats().size() - _benched.size())]
	if v.is_lesson():
		title_label.text = "Избавься от карт"
	deal_label.text = tr("Раздача %d") % deal_no if v.mode() == "series" else ""
	if v.is_cup():
		deal_label.text = "Отбор 6 → 4" if deal_no == 1 else "Финал"
	if v.is_watching():
		deal_label.text = "Наблюдение"
	deal_label.visible = not deal_label.text.is_empty()
	_dress_room(v)
	var ranks: Array = v.lesson_task().get("ranks", [])
	if d.get("min_rank", 0) > 0:
		ranks = range(int(d.min_rank), Cards.RANK_COUNT)
	for row: RankRow in [rank_strip, picker]:
		row.show_ranks(ranks)
	rank_strip.set_state(v.dead_ranks(), -1)
	_show_deck(int(d.get("deck", 0)))
	_render_seats()
	_refresh_aim()
	trick.render(v, _can_check())
	var own := v.seat(v.own_seat())
	var own_minus: int = (own.get("minus", []) as Array).size()
	_show_own_minus(own_minus)
	hand_head_label.text = "—"
	_show_own_counts(v.hand().size() if v.me() >= 0 else int(own.get("cards", 0)), own_minus)
	if not award_fx.is_playing():
		_show_own_bonus()
	hand.setup(v.hand(), _can_preselect(), _selected)
	_render_controls()
	_render_side()
	_render_overlays()


## Who does not play the final: eliminated and without a part in its deal. Who surrenders during the final
## keeps the seat (a bot plays the cards out), so the list only shrinks until the next deal.
func _settle_bench(v: TableView) -> void:
	var idle: Array[int] = []
	if v.is_cup_final():
		for s: Dictionary in v.seats():
			if not bool(s.get("alive", true)) and not bool(s.get("out", false)) and int(s.get("cards", 0)) == 0 and (s.get("minus", []) as Array).is_empty():
				idle.append(int(s["seat"]))
	var deal_no := int(v.data.get("deal_no", 0))
	if deal_no == _bench_deal:
		idle = idle.filter(func(seat: int) -> bool: return _benched.has(seat))
	_bench_deal = deal_no
	_benched = idle


func _render_bench() -> void:
	var out: Array = []
	for seat in _benched:
		if seat != _view.own_seat():
			out.append(_view.seat(seat))
	bench.vertical = not _landscape()
	bench.setup(out)


## The bench: on a phone at the right edge of the cloth, opposite the deck, where the widest packet leaves
## room too; on a wide screen in line with the top bar over the side panel, clear of the seats and the rail.
func _place_bench() -> void:
	if not bench.visible:
		return
	bench.vertical = not _landscape()
	bench.reset_size()
	var at := Vector2.ZERO
	if _landscape() and side_right.is_visible_in_tree():
		var panel := side_right.get_global_rect()
		at = Vector2(panel.get_center().x, menu_button.get_global_rect().get_center().y) - bench.size * 0.5
	else:
		var right := room_area.get_global_rect().end.x - bench_edge
		at = Vector2(right - bench.size.x, deck_stack.base_rect_global().get_center().y - bench.size.y * 0.5)
	bench.global_position = at


func _render_seats() -> void:
	var v := _view
	var d := v.deal()
	var dphase := v.deal_phase()
	var order := _opponents()
	# The author of the last packet says its rank aloud over the portrait, also while the opened card
	# lies on the cloth: the two side by side tell a bluff from the truth.
	var claimed := dphase in ["reply", "reveal"]
	var say := Cards.shout(int(d.get("claim", -1)), int(d.get("packet", 0))) if claimed else ""
	# Masha has a line of her own in the first mission.
	if claimed and not str(d.get("line", "")).is_empty():
		say = str(d["line"])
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
			if _deck_back != null:
				node.hand_stack.back_texture = _deck_back
			node.ev_seat_pressed.connect(_open_player)
			node.ev_bubble_changed.connect(_queue_bubble_lanes)
			_seat_nodes[seat] = node
		var acting := (dphase == "open" or dphase == "reply") and int(d.get("actor", -1)) == seat
		var target := claimed and int(d.get("last", -1)) == seat
		var ratio := _turn_left / _turn_total if acting and _turn_total > 0.0 else -1.0
		node.setup(s, str(s.get("name", "")), acting, target, ratio)
		node.set_say(say if target else "")
	_render_bench()
	_place_seats()


## Opponents along the far rail as on the mocks (`club_layout`: 3 or 5 of them, 4 for
## who watches a final they did not reach), the rail under them;
## the only opponent of the first mission takes the middle place of three.
func _place_seats() -> void:
	var order := _opponents()
	if order.is_empty() or seats_layer.size.x <= 0.0:
		return
	var seats: Array[TableSeat] = []
	for s in order:
		var seat_node: TableSeat = _seat_nodes.get(int(s["seat"]))
		if seat_node != null:
			seats.append(seat_node)
	if seats.size() != order.size():
		return
	var places := clampi(order.size(), 3, 5)
	if seats.size() == 1:
		seats = [null, seats[0], null]
	if _landscape():
		_set_club_pad(0.0)
		_place_seats_club_wide(seats, places)
	else:
		_set_club_pad(_club_pad(_club_scale()))
		_place_seats_club_phone(seats, places)
	_queue_room()
	_refresh_aim.call_deferred()
	_queue_bubble_lanes()


## Bubbles of neighbouring seats may overlap (a reaction over a claim): once per frame at most, the
## try one row, then two, preserving the claim if there is no room.
func _queue_bubble_lanes() -> void:
	if _lanes_queued:
		return
	_lanes_queued = true
	_separate_bubbles.call_deferred()


func _separate_bubbles() -> void:
	_lanes_queued = false
	if seats_layer == null or not is_inside_tree():
		return
	var keys := _seat_nodes.keys()
	keys.sort()
	var nodes: Array[TableSeat] = []
	var items: Array = []
	var blockers: Array = []
	for key in keys:
		var node: TableSeat = _seat_nodes[key]
		if not is_instance_valid(node):
			continue
		blockers.append(node.portrait_rect_global())
		var info := node.lane_info()
		if not info.is_empty():
			nodes.append(node)
			items.append(info)
	var lanes := BubbleLanes.resolve(items, blockers, seats_layer.global_position.y, bubble_lane_gap)
	for i in nodes.size():
		nodes[i].apply_lane(lanes[i])


## Portrait: each seat where the phone mock has it, y counted from the top of the safe frame; the
## rail's top middle at `ClubLayout.rail_top`, the cloth (deck, packet) from its lower edge on.
func _place_seats_club_phone(seats: Array[TableSeat], places: int) -> void:
	var lay := club_layout
	var k := _club_scale()
	var origin := _club_origin(k)
	var layer := seats_layer.global_position
	var widths := lay.seat_widths(places)
	var drops := lay.seat_drops(places)
	var height := lay.seat_height(places) * k
	var x := lay.seat_margin(places)
	for j in seats.size():
		var w := widths[mini(j, widths.size() - 1)]
		var node := seats[j]
		if node != null:
			node.set_body_height(height)
			node.size = Vector2(w * k, seat_top_room + height)
			node.position = origin + Vector2(x, lay.seat_top(places) + drops[mini(j, drops.size() - 1)]) * k - Vector2(0.0, seat_top_room) - layer
		x += w + lay.seat_gap(places)
	var apex := origin + Vector2(lay.width * 0.5, lay.rail_top) * k
	seats_layer.custom_minimum_size.y = maxf(0.0, apex.y + club_room.rail_reach() * k - layer.y)
	_rail = {"apex": apex - layer, "k": k, "power": club_room.rail_power, "main": Rect2(origin, Vector2(lay.width * k, room_area.size.y))}


## Landscape: the compact panels leave the upper part of the screen free for a wider arc.
func _place_seats_club_wide(seats: Array[TableSeat], places: int) -> void:
	var lay := club_layout
	var n := seats.size()
	var area := seats_layer.size
	var widths := lay.seat_widths(places)
	var drops := lay.seat_drops(places)
	var gap := lay.seat_gap(places)
	var row := gap * (n - 1)
	var widest := 0.0
	var lowest := 0.0
	for j in n:
		row += widths[mini(j, widths.size() - 1)]
		widest = maxf(widest, widths[mini(j, widths.size() - 1)])
		lowest = maxf(lowest, drops[mini(j, drops.size() - 1)])
	var k := minf(club_room.fit_scale(room_area.size.x), area.x / row)
	k = minf(k, (club_seat_width_wide_3 if places == 3 else club_seat_width_wide_5) / widest)
	var h := lay.seat_height(places) * k
	# Spread the seats along the rail without increasing their height on short screens.
	var span := minf(club_room.size.x * (0.52 if places == 3 else 0.70), area.x * 1.5)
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
		if node == null:
			continue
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


## The first view: the room lays out its seats.
func _open_room() -> void:
	_room_open = true
	_log.info("room", {"players": _view.seats().size()})
	_place_seats.call_deferred()
	_fit_cloth.call_deferred()


func _queue_room() -> void:
	if not _room_queued:
		_room_queued = true
		_place_room.call_deferred()


## The rail apex of the seats (seats layer coordinates) goes to the room in global coordinates; on a
## portrait screen the claim fan stands where the phone mock has it.
func _place_room() -> void:
	_room_queued = false
	if _rail.is_empty() or not is_inside_tree():
		return
	var origin := seats_layer.global_position
	var main: Rect2 = _rail.get("main", room_area.get_global_rect())
	var apex := origin + (_rail["apex"] as Vector2)
	club_room.apply(main, apex, float(_rail["k"]), float(_rail["power"]))
	lesson_cue.place_at(apex, float(_rail["k"]))
	_aim_lesson.call_deferred()
	_place_hints.call_deferred()
	if _landscape():
		trick.set_fan_slot(Rect2(), 0.0)
		_picker_box = Rect2()
		_count_scale = 1.0
		_restore_deck()
	else:
		_place_board_club()
	_place_bench()


## Portrait club: the claim fan, the rank picker and the opened card in the middle of the column as
## on the phone mock (the fan moves down by `fan_follow` of the extra board height); the deck at the
## table's left edge, partly beyond it, between the rail and the hand (`ClubLayout.deck_between`, its
## token counted in), in every state. The widest packet
## keeps clear of the deck's visible part and its token; should it need more room, the deck hides more
## (up to `ClubLayout.deck_hidden_max`). The hand and the bottom bar stand as on the other tables.
func _place_board_club() -> void:
	var lay := club_layout
	var k := _club_scale()
	var origin := _club_origin(k)
	var drop := hand_frame.global_position.y - (origin.y + lay.hand_top * k)
	var follow := Vector2(0.0, maxf(0.0, drop) * lay.fan_follow)
	var board := Rect2(Vector2.ZERO, trick.size)
	var slot := Rect2(origin + lay.fan_box.position * k + follow - trick.global_position, lay.fan_box.size * k).intersection(board)
	var card := lay.fan_card_height * k
	var pick := Rect2(origin + lay.picker_box.position * k + follow - trick.global_position, lay.picker_box.size * k)
	_picker_box = pick.intersection(board)
	_count_scale = lay.count_card_height / lay.deck_card_height
	var height := lay.deck_card_height * k
	var width := height * deck_stack.card_size.x / deck_stack.card_size.y
	var token := deck_stack.card_size.x / deck_stack.card_size.y * lay.count_card_height * k * count_token_share
	var below := maxf(0.0, lay.deck_count_offset.y * k + token * 0.5)
	var middle := lerpf(club_room.rail_bottom_at(_table_edge()), hand_frame.global_position.y, lay.deck_between) - below * 0.5
	var hidden := lay.deck_hidden
	_place_deck_club(Vector2(_table_edge() + width * (0.5 - hidden), middle), height)
	var side := _deck_side(k)
	var need := trick.fan_width(lay.fan_most_cards, slot, card) - (trick.size.x - 2.0 * side)
	if need > 0.0 and hidden < lay.deck_hidden_max:
		# Hiding more frees room only until the token meets its margin.
		var least := _table_edge() + (lay.deck_count_margin + lay.fan_deck_gap) * k + token - trick.global_position.x
		var give := minf(need * 0.5, side - least)
		if give > 0.0:
			hidden = minf(lay.deck_hidden_max, hidden + give / width)
			_place_deck_club(Vector2(_table_edge() + width * (0.5 - hidden), middle), height)
	trick.set_fan_slot(slot, card, _deck_side(k))
	_fit_picker()


## Left edge of the table on screen (the main column): the deck lies partly beyond it.
func _table_edge() -> float:
	return maxf(room_area.get_global_rect().position.x, get_viewport().get_visible_rect().position.x)


## Room the widest packet leaves free at each side of the board: the deck's visible part and its
## token, and `ClubLayout.fan_deck_gap`.
func _deck_side(k: float) -> float:
	var token := deck_label.get_global_transform() * Rect2(Vector2.ZERO, deck_label.size)
	var right := maxf(deck_stack.base_rect_global().end.x, token.end.x)
	return maxf(0.0, right + club_layout.fan_deck_gap * k - trick.global_position.x)


## Deck of the phone layout: its stack scaled to `card_height`, the middle of its bottom card on
## `center` (global px).
func _place_deck_club(center: Vector2, card_height: float) -> void:
	var deck := deck_stack.get_parent() as Control
	if _deck_home.is_empty():
		_deck_home = {"deck": _offsets(deck), "stack": _offsets(deck_stack), "scale": deck_stack.scale}
	var s := card_height / deck_stack.card_size.y
	var size := deck_stack.size * s
	deck.global_position = center - size * 0.5
	deck.size = size
	deck_stack.scale = Vector2.ONE * s
	deck_stack.position = deck_stack.pivot_offset * (s - 1.0)
	deck.global_position += center - deck_stack.base_rect_global().get_center()
	_place_deck_count()


func _restore_deck() -> void:
	if _deck_home.is_empty():
		return
	_set_offsets(deck_stack.get_parent() as Control, _deck_home["deck"])
	_set_offsets(deck_stack, _deck_home["stack"])
	deck_stack.scale = _deck_home["scale"]
	_deck_home = {}
	_place_deck_count.call_deferred()


## Deck count token on the middle of the deck's bottom edge (upright, whatever the deck's tilt); on
## a club phone near the bottom right corner of its bottom card, whole on screen. Both tokens
## `count_token_share` of the deck card's width across.
func _place_deck_count() -> void:
	if not is_inside_tree():
		return
	var d := deck_stack.card_size.x * deck_stack.get_global_transform().get_scale().x * count_token_share * _count_scale
	deck_label.reset_size()
	deck_label.pivot_offset = deck_label.size * 0.5
	deck_label.scale = Vector2.ONE * d / maxf(1.0, deck_label.size.x)
	var parent := deck_label.get_parent() as Control
	var at := deck_stack.bottom_center_global()
	if not _deck_home.is_empty():
		var k := _club_scale()
		at = deck_stack.base_rect_global().end + club_layout.deck_count_offset * k
		at.x = maxf(at.x, _table_edge() + club_layout.deck_count_margin * k + d * 0.5)
	deck_label.position = parent.get_global_transform().affine_inverse() * at - deck_label.size * 0.5
	trick.set_count_diameter(d)


static func _offsets(node: Control) -> Array[float]:
	return [node.offset_left, node.offset_top, node.offset_right, node.offset_bottom]


static func _set_offsets(node: Control, offsets: Array[float]) -> void:
	node.offset_left = offsets[0]
	node.offset_top = offsets[1]
	node.offset_right = offsets[2]
	node.offset_bottom = offsets[3]


## The hand takes the lower part of the board: on a phone the mock's frame height, never below
## `hand_min` (the rows of a deep hand share it, `HandFan`, and must stay readable).
func _fit_cloth() -> void:
	var pc := _pc_table()
	_fit_bar(pc)
	hand.set_pc(pc)
	if pc:
		hand_area.custom_minimum_size.y = clampf(cloth.size.y * hand_share_pc, hand_min_wide, hand_max)
	elif _landscape():
		hand_area.custom_minimum_size.y = clampf(cloth.size.y * hand_share_wide, hand_min_wide, hand_max)
	else:
		hand_area.custom_minimum_size.y = clampf((club_layout.hand_bottom - club_layout.hand_top) * _club_scale(), hand_min, hand_max)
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
		var top := maxf(picker_margin, lesson_cue.bottom() - trick.global_position.y + picker_margin)
		var area := Rect2(picker_margin, top, trick.size.x - picker_margin * 2.0, trick.size.y - picker_margin - top)
		picker.fit(area, picker_valign, deck.get_rect())
	var grid := picker.size * picker.scale
	trick.check_light.material = null
	trick.check_light.size = grid * Vector2(1.55, 1.65)
	trick.check_light.position = picker.position + (grid - trick.check_light.size) * 0.5


## The bottom bar of a PC is lower and closer to the hand; a phone keeps the sizes of the scene.
func _fit_bar(pc: bool) -> void:
	if pc == not _bar_home.is_empty():
		return
	var split := hand_area.get_parent() as Control
	var plates: Array[Control] = [own_plate, turn_plate.get_parent() as Control, reactions_button]
	if pc:
		_bar_home = {"bar": bottom_bar.custom_minimum_size.y, "gap": split.offset_bottom, "plate": plates.map(func(plate: Control) -> float: return plate.custom_minimum_size.y)}
	bottom_bar.custom_minimum_size.y = bar_height_pc if pc else float(_bar_home["bar"])
	split.offset_bottom = -bar_gap_pc if pc else float(_bar_home["gap"])
	for i in plates.size():
		plates[i].custom_minimum_size.y = bar_plate_pc if pc else float(_bar_home["plate"][i])
	if not pc:
		_bar_home = {}


## A wide screen of a PC; a phone turned on its side keeps the phone's hand and bar.
func _pc_table() -> bool:
	return _landscape() and not (OS.has_feature("mobile") or OS.has_feature("web_android") or OS.has_feature("web_ios"))


func _landscape() -> bool:
	var screen := get_viewport().get_visible_rect().size
	return screen.x > screen.y


## Opponents clockwise, starting with the player after me (a watcher keeps the seat they left); the final of
## a tournament has only its four players.
func _opponents() -> Array:
	var seats := _view.seats()
	var me := _view.own_seat()
	var out: Array = []
	for k in seats.size():
		var i := (me + 1 + k) % seats.size() if me >= 0 else k
		if i != me and not _benched.has(i):
			out.append(seats[i])
	return out


func _my_turn() -> bool:
	return _view.is_my_turn() and not _busy and not _away and not _return_pending and not _move_pending and _lesson_asks()


## The lesson lets the player move only once it has said its words; any other table always does.
func _lesson_asks() -> bool:
	return not _view.is_lesson() or bool(_view.lesson_task().get("ask", false))


## The first mission is short: the shows and pauses of the table run this much faster there.
func _lesson_pace() -> float:
	return maxf(1.0, float(_view.lesson_task().get("pace", 1.0)))


func _can_check() -> bool:
	return _my_turn() and _view.deal_phase() == "reply"


func _can_preselect() -> bool:
	if (_busy and _hand_replay_busy) or _away or _return_pending or _move_pending:
		return false
	if _view.me() < 0 or _view.phase() != "playing":
		return false
	return bool(_view.seat(_view.me()).get("alive", true)) and _view.deal_phase() in ["open", "reply"]


func _can_select() -> bool:
	if not _my_turn():
		return false
	var d := _view.deal()
	return _view.deal_phase() == "open" or (_view.deal_phase() == "reply" and not bool(d.get("mandatory", false)))


func _render_controls() -> void:
	var v := _view
	var d := v.deal()
	var dphase := v.deal_phase()
	var mine := _my_turn()
	var mandatory := bool(d.get("mandatory", false))
	var opening := v.is_my_turn() and dphase == "open"
	var replying := v.is_my_turn() and dphase == "reply"
	var chosen := _selected.size()
	hand.set_selectable(_can_preselect())
	first_games.hint(_hint_kind(), _turn_key, chosen, _claim)
	lesson_cue.tell([] if _busy or _move_pending else v.lesson_task().get("cue", []))
	lesson_cue.settle(_dealt_with(opening))
	# Leave the cloth clear until the deal, refill or four has finished.
	_show_picker(opening and not _busy and _lesson_asks())
	picker.set_state(v.dead_ranks(), _claim, mine)
	# Keep the turn plate until the action is ready to submit.
	declare_button.visible = opening and mine and chosen > 0 and _claim >= 0
	declare_button.disabled = not mine or chosen == 0 or _claim < 0
	declare_badge.text = str(chosen)
	check_button.visible = false
	check_button.disabled = not mine
	transfer_button.visible = mine and replying and not mandatory and chosen > 0
	transfer_button.disabled = not _can_select() or chosen == 0
	transfer_badge.text = str(chosen)
	back_button.visible = false
	var ready_to_play := (declare_button.visible and not declare_button.disabled) or (transfer_button.visible and not transfer_button.disabled)
	action_light.illuminate(0.64 if ready_to_play else 0.0)
	turn_plate.visible = not (declare_button.visible or transfer_button.visible)
	turn_plate.theme_type_variation = &"NoirBoardMine" if mine else &"NoirBoard"
	var invite_hand := _can_select() and chosen == 0
	hand.set_action_available(invite_hand)
	hand_turn_light.illuminate(maxf(FeltLight.CARD_POWER, _flare(FirstGames.HAND)) if invite_hand and _lesson_lit("hand") else 0.0)
	hand.modulate = Color(0.74, 0.76, 0.77) if _move_pending or (_can_check() and mandatory) else Color.WHITE
	trick.set_check_available(_can_check(), mandatory, mine and picker.visible and _claim < 0,
		_lesson_lit("picker" if opening else "packet"), _flare(FirstGames.PICKER if opening else FirstGames.PACKET))
	if not _busy:
		_cancel_turn_fade()
	_render_plate()
	_update_timer()
	_fit_picker()
	_aim_lesson()
	_place_hints()


## What the player has done of this move: chosen cards answer the packet and the hand, a named rank
## the picker.
func _dealt_with(opening: bool) -> Array[String]:
	var done: Array[String] = []
	if not _selected.is_empty():
		done.append(LessonCue.HAND)
		if not opening:
			done.append(LessonCue.PACKET)
	if _claim >= 0:
		done.append(LessonCue.PICKER)
	return done


## Masha's phrase lights only what it is about; between her phrases and on other tables all lights work.
func _lesson_lit(what: String) -> bool:
	return lesson_cue.light() in ["", what]


## The light of the first mission goes to what Masha's phrase is about, and to her.
func _aim_lesson() -> void:
	var spot := Rect2()
	match lesson_cue.light():
		"packet":
			spot = _bounds(trick.backs.get_children())
		"hand":
			var rank := int(lesson_cue.current().get("rank", -1))
			spot = _bounds(hand.fan.get_children().filter(func(face: CardFace) -> bool: return rank < 0 or Cards.rank_of(face.card) == rank))
		"picker":
			spot = Rect2(picker.global_position, picker.size * picker.get_global_transform().get_scale())
	var speaker := Rect2()
	for node: TableSeat in _seat_nodes.values():
		speaker = node.portrait_rect_global()
	lesson_cue.light_up(spot, speaker)


## The box around these controls on screen, turned ones included.
static func _bounds(parts: Array) -> Rect2:
	var out := Rect2()
	for part: Control in parts:
		var box := part.get_global_transform() * Rect2(Vector2.ZERO, part.size)
		out = out.merge(box) if out.has_area() else box
	return out


## Which hint fits the local player's moment, "" = none.
func _hint_kind() -> String:
	if not _my_turn():
		return ""
	if _view.deal_phase() == "open":
		return FirstGames.OPEN
	return FirstGames.CHECK if bool(_view.deal().get("mandatory", false)) else FirstGames.REPLY


## Brightness a hint asks for under its cards, 0 = none now.
func _flare(what: String) -> float:
	return hint_flare if first_games.light() == what else 0.0


## The hint clouds and Masha's words stand by the packet, the picker and the hand as they lie now.
func _place_hints() -> void:
	var ranks := Rect2(picker.global_position, picker.size * picker.get_global_transform().get_scale())
	var packet := _bounds(trick.backs.get_children())
	var low := ranks if picker.visible else packet
	if not picker.visible and trick.pile_label.is_visible_in_tree():
		low = low.merge(_bounds([trick.pile_label]))
	var spots := {
		FirstGames.PACKET: packet,
		FirstGames.HAND: _bounds(hand.fan.get_children()),
		FirstGames.PICKER: ranks,
	}
	for words: Control in [first_games, lesson_cue]:
		words.place(spots, low.end.y, _landscape(), room_area.get_global_rect().end.x)


## The turn plate alone (text, look, clock): the replay changes its caption without touching the hand.
## A replay is local motion: it owns the caption, never shows a network wait, and the clock stays off
## during it and on a settled check reveal; only a real pending move shows it (pulsing).
func _render_plate() -> void:
	var v := _view
	var dphase := v.deal_phase()
	var pending := _move_pending and not _busy
	# Only the player name may be shortened, in the same size while the replay dims it.
	var show_actor := _busy_text not in ["", REVEAL_TEXT] if _busy else (not v.is_my_turn() and dphase in ["open", "reply"])
	var must_check := show_actor and dphase == "reply" and bool(v.deal().get("mandatory", false))
	if must_check:
		turn_label.add_theme_font_size_override("font_size", 26)
	else:
		turn_label.remove_theme_font_size_override("font_size")
	turn_label.theme_type_variation = &"NoirTurnWait" if show_actor else &"NoirTurnLabel"
	turn_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS if show_actor else TextServer.OVERRUN_NO_TRIMMING
	turn_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL if show_actor else Control.SIZE_FILL
	if _busy:
		turn_label.text = _busy_text
	elif pending:
		turn_label.text = "Ждём ответа…" if _wait_seconds >= SLOW_REPLY_SEC else "Отправляем…"
	else:
		turn_label.text = _label_for(v)
	# While the old bot name fades, the clock keeps its place (so the name's width does not jump) but is invisible.
	if _actor_busy():
		turn_hourglass.self_modulate.a = 0.0
	else:
		turn_hourglass.self_modulate.a = 1.0
		# Nobody hurries the player in the first mission.
		turn_hourglass.visible = pending or (not (v.is_lesson() and v.is_my_turn()) and not _busy and not must_check and dphase != "reveal")
	_set_wait_indicator(pending)


## A replay is running over an opponent's name caption (the old name still shows, fading out).
func _actor_busy() -> bool:
	return _busy and _busy_text not in ["", REVEAL_TEXT]


## The plate text of a settled view (no pending move, no replay).
func _label_for(v: TableView) -> String:
	var d := v.deal()
	var dphase := v.deal_phase()
	if dphase == "done" or v.phase() == "interlude":
		return "Раздача окончена"
	if dphase == "reveal":
		return REVEAL_TEXT
	if v.is_my_turn():
		if v.is_lesson():
			return _lesson_label(dphase, bool(d.get("mandatory", false)))
		return "Ваш ход"
	var actor_name := v.seat_name(v.actor())
	var text := tr("Ходит %s") % actor_name
	if dphase == "reply" and bool(d.get("mandatory", false)):
		text = tr("%s · проверка") % (actor_name if actor_name.length() <= 6 else actor_name.left(5) + "…")
	# The seat the watcher left has no portrait to shout its claim from.
	if v.is_watching() and dphase == "reply" and int(d.get("last", -1)) == v.own_seat():
		text = "%s %s" % [Cards.shout(int(d.get("claim", -1)), int(d.get("packet", 0))), text]
	return text


## The first mission says on the plate what the hands can do.
static func _lesson_label(dphase: String, mandatory: bool) -> String:
	if dphase == "open":
		return "Положи карты"
	return "Открой карту" if mandatory else "Открой или клади"


func _set_busy_label(text: String) -> void:
	_busy_text = text
	if _busy:
		_render_plate()
		_update_timer()


## The old caption dims while the spark leaves; the new one is set by `_apply` when the replay ends.
func _fade_turn_label() -> void:
	_cancel_turn_fade()
	_turn_fade = create_tween()
	_turn_fade.tween_property(turn_label, "modulate:a", 0.0, turn_label_fade_sec)
	_turn_fade.tween_callback(_set_busy_label.bind(""))


func _cancel_turn_fade() -> void:
	if _turn_fade != null:
		_turn_fade.kill()
		_turn_fade = null
	if is_instance_valid(turn_label):
		turn_label.modulate.a = 1.0


## The rank picker stands in the packet's place: one shows, the other hides, always together
## (cards landing after an opening move need the packet back before the next render).
func _show_picker(on: bool) -> void:
	picker.visible = on
	trick.backs.get_parent().visible = not on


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
	# Behind the fading old name the seconds keep their slot and text, only invisible.
	if _actor_busy():
		turn_seconds.self_modulate.a = 0.0
	else:
		turn_seconds.self_modulate.a = 1.0
		turn_seconds.visible = timed
	var seconds := int(ceilf(minf(_turn_left, _turn_total)))
	var suffix := tr("  · %d с") % seconds if timed else ""
	if transfer_button.visible:
		transfer_button.text = tr("Перевести") + suffix
	if declare_button.visible:
		declare_button.text = tr("Объявить") + suffix
	if not timed or not turn_glow.visible:
		turn_glow.ratio = 1.0
		turn_glow.stop_pulse()
	if not timed:
		return
	if turn_glow.visible:
		turn_glow.start_pulse()
	turn_seconds.text = (tr("· %d с") if _view.is_my_turn() else tr("%d с")) % seconds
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
	# The newest move stays in sight once the list has laid itself out.
	await get_tree().process_frame
	if is_inside_tree():
		history_scroll.scroll_vertical = ceili(history_scroll.get_v_scroll_bar().max_value)


func _render_overlays() -> void:
	var v := _view
	var me := v.seat(v.me())
	# A watcher cannot react; the empty side panel keeps its place but not its frame.
	reactions_button.visible = not v.is_watching()
	(quick_side.get_parent() as Control).visible = not v.is_watching()
	side_right.self_modulate.a = 0.0 if v.is_watching() else 1.0
	var deal_no := int(v.data.get("deal_no", 0))
	var away := _away and not _return_pending and v.phase() == "playing"
	if away and not away_dialog.visible:
		away_dialog.open_dialog("Вы отошли", "Два хода подряд пропущены. За вас играет бот, пока вы не вернётесь.", "Я тут")
	elif not away and away_dialog.visible:
		away_dialog.hide()
	if v.phase() == "playing" and bool(me.get("out", false)) and v.deal_phase() != "done" and _queue.is_empty() and not _finish_requested:
		_show_exit(deal_no, (me.get("minus", []) as Array).size())
	if v.me() >= 0 and v.mode() == "series" and not bool(me.get("alive", true)) and not _eliminated_shown and v.phase() == "playing":
		_eliminated_shown = true
		var rest: PackedStringArray = []
		for s in v.seats():
			if bool(s.get("alive", true)):
				rest.append(tr(str(s.get("name", ""))))
		watch_dialog.open_dialog(tr("Вы выбыли"), tr("У вас больше всего минусов. Продолжают: %s.") % ", ".join(rest), tr("Наблюдать за столом"), LEAVE_FREE)
	if v.phase() == "interlude":
		_open_round()
	elif round_dialog.visible:
		round_dialog.hide()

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
	_pending_pick = index
	sfx.play(sfx.cues.card_picked)
	_checking = false
	_wait_seconds = 0.0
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
	# One shuffle of a copy: the order sent is the order of the packet's slots (a check opens one of
	# them), so it is hidden from the pick order. The hand and the selection stay as they are.
	var cards := PlayOrder.shuffled(_selected)
	_wait_seconds = 0.0
	_move_pending = true
	_render_controls()
	match_events.ev_intent.emit(MatchOps.PLAY, {"cards": cards, "rank": rank})


# ------------------------------------------------------------------ animations

## Replay starts from what the screen shows now; the deck holds the cards still to be dealt.
func _begin_replay(events: Array, view: Dictionary) -> void:
	if events.is_empty() or events[0].get("t") != "collect":
		_stop_penalty()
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
		_open_final(view)
		_clear_for_deal()


## The final of a tournament is dealt: the players who did not reach it leave the row before the first card.
func _open_final(view: Dictionary) -> void:
	var next := TableView.new()
	next.set_view(view)
	_settle_bench(next)
	if _benched.is_empty():
		return
	for seat in _benched:
		if _seat_nodes.has(seat):
			(_seat_nodes[seat] as Node).queue_free()
			_seat_nodes.erase(seat)
	_log.info("final", {"benched": _benched})
	_render_bench()
	_place_seats()


## A new deal starts from empty hands, no minuses and no collected ranks.
func _clear_for_deal() -> void:
	_shown_hand.clear()
	_shown_cards = 0
	_shown_minus = 0
	_shown_dead = {}
	hand.show_incoming([], [])
	_show_own_counts(0, 0)
	for node in _seat_nodes.values():
		(node as TableSeat).clear_out()
		(node as TableSeat).show_counts(0, 0)
	rank_strip.set_state({}, -1)


## `entrance`: the deck has just been shuffled on an empty table (`_deal_entrance`).
func _animate(events: Array, entrance: bool = false) -> void:
	# Draws after a deal hand it out; any other draw refills the hands and lights the deck.
	var dealing := entrance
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
				dealing = true
				# «Раздача окончена» of the last deal must not stay over the new cards.
				_set_busy_label("")
				if not entrance:
					sfx.play(sfx.cues.shuffle)
			"play":
				await _animate_play(e, seat, count)
				if _hand_emptied(seat):
					await _animate_last_cards(seat)
			"reveal":
				_set_busy_label(REVEAL_TEXT)
				await _animate_verdict(e)
			"collect":
				if _busy_text == REVEAL_TEXT:
					_set_busy_label("")
				await _animate_collect(e, seat, count)
			"draw":
				# The whole run flies at once; its other events are already in the air.
				if index == 0 or str(events[index - 1].get("t", "")) != "draw":
					await _animate_draws(_draw_run(events, index), dealing)
			"four":
				await _animate_four(e, seat, index + 1 < events.size() and str(events[index + 1].get("t", "")) == "four")
			"out":
				await _animate_out(seat)
			"award":
				_show_award(e)
			"turn":
				var to := int(e.get("to", -1))
				var from := trick.center_global() if seat < 0 else _turn_anchor(seat, to)
				_fade_turn_label()
				await motion.pass_turn(from, _turn_anchor(to, seat))
				if to == _view.me() and to >= 0 and is_inside_tree():
					sfx.play(sfx.cues.my_turn)
	await _land_all()


func _land_all() -> void:
	for tween in _in_air:
		if tween != null and tween.is_valid() and tween.is_running():
			await tween.finished
	_in_air.clear()
	# A burning penalty light is part of the queue: the next move (a four's spotlight, a turn, the
	# final view) starts only once it is out. `ev_done` also fires when it is stopped, so no hang.
	if is_instance_valid(_penalty_light) and _penalty_light.fading:
		await _penalty_light.ev_done
		_penalty_light = null


## The player who took the pile gets the light: an opponent's portrait, or the own card counter.
## Keep the same light across separate reveal and collect events.
func _shine_penalty(seat: int) -> void:
	if not _verdict_line.is_empty():
		_show_bubble(seat, _verdict_line, null)
		_verdict_line = ""
	var light: PenaltyLight = null
	if seat >= 0 and seat == _view.own_seat():
		light = own_penalty_light
	else:
		var node: TableSeat = _seat_nodes.get(seat)
		if node != null:
			light = node.penalty_light
	if light == _penalty_light and is_instance_valid(light) and light.is_shining():
		return
	_stop_penalty()
	if light == null:
		return
	_penalty_light = light
	light.shine()


func _stop_penalty() -> void:
	if _penalty_light != null and is_instance_valid(_penalty_light):
		_penalty_light.stop()
	_penalty_light = null


## Own cards leave the hand; an opponent's leave the top of their stack.
func _animate_play(e: Dictionary, seat: int, count: int) -> void:
	var mine := seat == _view.me() and seat >= 0
	var sources: Array = []
	if mine:
		var played := _ints(e.get("cards", []))
		var fallback := Rect2(hand.global_center() - Vector2(36, 52), Vector2(72, 104))
		sources = PlayOrder.align(hand.take_flight_sources(played), played, fallback)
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
	_shine_penalty(seat)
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
		var n := mini(count, maxi(motion.max_flying, loose.size() + 1))
		# Each visible card leaves once. Only the stacked remainder may travel in groups.
		var singles := mini(loose.size(), n)
		var shares: Array[int] = []
		shares.resize(singles)
		shares.fill(1)
		if n > singles:
			shares.append_array(_shares(count - singles, n - singles))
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
	var lift := motion.collect_lift_px if mine else motion.opponent_collect_lift_px
	var tween := motion.fly_cards(flights, motion.collect_sec, lift, motion.COLLECT_OWN if mine else motion.COLLECT)
	if tween != null:
		await tween.finished
	if not is_inside_tree():
		return
	trick.pile_view.card_count = 0
	if is_instance_valid(_penalty_light):
		_penalty_light.fade()
	if count >= big_pile:
		var receiver: Control = hand.fan if node == null else node
		motion.shake(receiver)
		sfx.play(sfx.cues.avalanche_landed)


## The i-th card off the felt: loose pieces first, then the pile's top layers (`share` cards each).
func _take_from_table(flight: Dictionary, loose: Array, i: int, share: int) -> void:
	if i < loose.size():
		var piece: Dictionary = loose[i]
		flight["from"] = piece["rect"]
		flight["turn"] = piece.get("turn", 0.0)
		flight["claim_rank"] = piece.get("claim_rank", -1)
		flight["index_fit"] = piece.get("index_fit", 1.0)
		flight["depart"] = piece["depart"]
		if piece.has("card") and int(flight.get("card", piece["card"])) == int(piece["card"]):
			flight["card"] = int(piece["card"])
			flight["source_face"] = piece.get("source_face")
			flight["face_from"] = true
		return
	var pile := trick.pile_view
	flight["from"] = pile.top_rect_global
	flight["turn"] = pile.rest_turn
	flight["depart"] = func() -> void: pile.card_count -= share


## Deck → player, one card after another. The next player's cards leave as soon as these are off
## the deck, so a deal flows round the table.
## The draws in a row from `from`: the deck deals them without a stop, one card after another.
func _draw_run(events: Array, from: int) -> Array:
	var run: Array = []
	for i in range(from, events.size()):
		if str(events[i].get("t", "")) != "draw":
			break
		run.append(events[i])
	return run


## Cards leave the deck in the order of `draws`. The own ones get all their places in the hand first,
## so the fan is laid out once and no card in flight loses its place.
func _animate_draws(draws: Array, dealing: bool) -> void:
	var gap := motion.deal_stagger_sec
	var own: Array = []
	for e: Dictionary in draws:
		if _is_own_draw(e):
			own.append_array(_ints(e["cards"]))
	var targets: Array = []
	if not own.is_empty():
		_shown_hand.append_array(own)
		targets = hand.show_incoming(_shown_hand, own)
	var by_seat := {}
	var order := 0
	var own_index := 0
	for e: Dictionary in draws:
		var seat := int(e.get("seat", -1))
		var mine := _is_own_draw(e)
		var node: TableSeat = _seat_nodes.get(seat)
		for i in ((e["cards"] as Array).size() if mine else int(e.get("count", 0))):
			var flight := {"from": deck_stack.top_rect_global, "turn": deck_stack.card_turn(), "delay": order * gap, "depart": _deal_one.bind(dealing)}
			if mine:
				flight.merge({"target": targets[own_index], "card": own[own_index], "face_to": true, "match": true, "land": _own_card_landed})
				own_index += 1
			elif node != null:
				flight["to"] = node.landing_rect
				flight["land"] = node.add_cards.bind(1)
			else:
				flight["to"] = Rect2(_place_of(seat) - Vector2(20, 28), Vector2(40, 56))
			if not by_seat.has(seat):
				by_seat[seat] = {"kind": motion.DRAW_OWN if mine else motion.DRAW, "flights": []}
			by_seat[seat]["flights"].append(flight)
			order += 1
	for batch: Dictionary in by_seat.values():
		_in_air.append(motion.fly_cards(batch["flights"], motion.deal_sec, motion.deal_lift_px, batch["kind"]))
	if order > 0:
		await get_tree().create_timer(order * gap).timeout


func _is_own_draw(e: Dictionary) -> bool:
	var seat := int(e.get("seat", -1))
	return seat >= 0 and seat == _view.me() and e.has("cards")


## «Четвёрка»: everybody sees it full screen under a spotlight on the player who collected it; the
## cards fly into their rank on the strip under the title while a «−1» flies to that player (`FourBurst`).
func _animate_four(e: Dictionary, seat: int, more: bool = false) -> void:
	var rank := int(e.get("rank", 0))
	# The rank strip slides out under the title; the four leaves the game towards its rank there.
	await _show_burn(true)
	if not is_inside_tree():
		return
	var cards: Array[int] = []
	for suit in 4:
		cards.append(rank * 4 + suit)
	var mine := seat == _view.me() and seat >= 0
	var node: TableSeat = _seat_nodes.get(seat)
	var sources: Array = []
	var target := Rect2(_place_of(seat) - Vector2(48, 48), Vector2(96, 96))
	var badge := Rect2(target.end - Vector2(44, 96), Vector2(44, 44))
	if mine:
		_four_sources = hand.take_flight_sources(cards)
		for source in _four_sources:
			sources.append(source["rect"])
		target = own_plate.get_global_rect()
		badge = own_minus_badge.get_global_rect()
	elif node != null:
		var top := node.stack_rect()
		for i in 4:
			sources.append(top)
		target = node.portrait.get_global_rect()
		badge = node.minus_badge.get_global_rect()
	if sources.is_empty():
		sources.append(target)
	_four_seat = seat
	_four_rank = rank
	four_burst.speed = _lesson_pace()
	await four_burst.play(cards, sources, mine and sources.size() == 4, rank_strip.global_center(rank), target, badge)
	_four_sources.clear()
	_four_seat = -1
	_four_rank = -1
	_burned[mine] = rank
	if not is_inside_tree() or more:
		return
	await get_tree().create_timer(burn_hold_sec / _lesson_pace()).timeout
	if is_inside_tree():
		await _show_burn(false)
	if is_inside_tree():
		await _tell_burned()


## Masha explains the fours that have just burned; the player's own minus matters more. Her word comes
## only while the game goes on, and never over an open dialog.
func _tell_burned() -> void:
	await _hear_masha_out()
	var burned := _burned
	_burned = {}
	if not _game_goes_on or _dialog_open():
		return
	var mine := burned.has(true)
	first_games.tell_four(burned[mine], mine)
	await _hear_masha_out()


func _dialog_open() -> bool:
	return get_children().any(func(child: Node) -> bool: return child is ModalDialog and child.visible)


## Keep the hand still until the last card lifts off, so the launch points stay valid.
func _leave_for_four(index: int) -> void:
	if _four_seat == _view.me() and _four_seat >= 0:
		if index < _four_sources.size():
			var source: Dictionary = _four_sources[index]
			(source["depart"] as Callable).call()
			_shown_hand.erase(source["card"])
			_shown_cards = _shown_hand.size()
			_show_own_counts(_shown_cards, _shown_minus)
		if index == 3:
			_four_sources.clear()
			hand.show_incoming(_shown_hand, [])
	elif _seat_nodes.has(_four_seat):
		(_seat_nodes[_four_seat] as TableSeat).add_cards(-1)


## The four has gone into its rank on the strip: the rank closes.
func _close_four_rank() -> void:
	sfx.play(sfx.cues.four_stored)
	if _four_rank < 0:
		return
	_shown_dead[_four_rank] = _four_seat
	rank_strip.set_state(_shown_dead, -1)
	rank_strip.pulse(_four_rank)


## The «−1» of a four has landed on its player's badge.
func _count_four_minus() -> void:
	sfx.play(sfx.cues.four_penalty)
	if _four_seat < 0:
		return
	if _four_seat == _view.me():
		_shown_minus += 1
		_show_own_counts(_shown_cards, _shown_minus)
	elif _seat_nodes.has(_four_seat):
		(_seat_nodes[_four_seat] as TableSeat).add_minus(1)


## After a play: the player's hand on screen is empty, so the next move can only be a check.
func _hand_emptied(seat: int) -> bool:
	if seat < 0:
		return false
	if seat == _view.me():
		return _shown_hand.is_empty()
	var node: TableSeat = _seat_nodes.get(seat)
	return node != null and node.cards_shown() == 0


## A check: the opened card turns over and lies in sight; the claimant's bubble still says the claim.
func _animate_verdict(e: Dictionary) -> void:
	var truth := bool(e.get("truth", false))
	_log.info("verdict", {"truth": truth, "checker": int(e.get("seat", -1)), "loser": int(e.get("loser", -1)), "count": int(e.get("count", 0))})
	var checker := int(e.get("seat", -1))
	_verdict_line = str(e.get("says", ""))
	if not str(e.get("doubt", "")).is_empty():
		_show_bubble(checker, str(e["doubt"]), null)
		await get_tree().create_timer(doubt_sec / _lesson_pace()).timeout
		if not is_inside_tree():
			return
	var draw_first := checker >= 0 and checker != _view.me() and trick.backs.get_child_count() > 1
	if not draw_first:
		sfx.token_left(&"reveal")
	music_events.ev_music_reveal.emit()
	await trick.show_check(e, _pending_pick if checker == _view.me() else -1, draw_first)
	if is_inside_tree():
		sfx.token_landed(&"reveal")
		await get_tree().create_timer(verdict_hold_sec / _lesson_pace()).timeout


## An empty hand forces a check. Only a later out event confirms the exit.
func _animate_last_cards(seat: int) -> void:
	_log.info("last_cards", {"seat": seat})
	sfx.play(sfx.cues.last_cards)
	_glow_zero_count(seat, trick.last_light_sec())
	await trick.alarm_packet()


## The emptied count brightens softly with the packet's light; no text or colour change.
func _glow_zero_count(seat: int, sec: float) -> void:
	if seat == _view.me():
		_stop_own_count_glow()
		_own_count_tween = create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
		_own_count_tween.tween_property(hand_head_label, "self_modulate", Color(1.3, 1.3, 1.3), sec * 0.45)
		_own_count_tween.tween_property(hand_head_label, "self_modulate", Color.WHITE, sec * 0.55)
		return
	var node: TableSeat = _seat_nodes.get(seat)
	if node != null:
		node.glow_count(sec)


func _stop_own_count_glow() -> void:
	if _own_count_tween != null:
		_own_count_tween.kill()
		_own_count_tween = null
	hand_head_label.self_modulate = Color.WHITE


## A player without cards leaves the deal. An opponent's seat glints and melts into the muted look
## at once (nothing waits for it, so a run of exits costs no time). The own exit lights the own count
## softly before the watch dialog opens.
func _animate_out(seat: int) -> void:
	_log.info("out", {"seat": seat})
	sfx.play(sfx.cues.player_out)
	if seat >= 0 and seat == _view.me():
		_stop_own_count_glow()
		_own_count_tween = create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
		_own_count_tween.tween_property(hand_head_label, "self_modulate", own_exit_accent, own_exit_accent_sec * 0.4)
		_own_count_tween.tween_property(hand_head_label, "self_modulate", Color.WHITE, own_exit_accent_sec * 0.6)
		# A timer, not the tween: a killed tween never reports `finished`.
		await get_tree().create_timer(own_exit_accent_sec).timeout
		return
	var node: TableSeat = _seat_nodes.get(seat)
	if node != null:
		node.show_out()


func _show_exit(deal_no: int, minus: int) -> void:
	var place := int(_view.data.get("decided_place", 0))
	if _watch_seen_deal == deal_no and (place <= 0 or _place_seen_deal == deal_no):
		return
	_watch_seen_deal = deal_no
	var free := _view.leave_cost() == "free"
	var title := "Вы вышли из раздачи"
	var body := out_dialog_text(minus)
	if place > 0:
		_place_seen_deal = deal_no
		title = "Победа!" if place == 1 else "Поздравляем!"
		body = tr("Вы заняли %d-е место%s") % [place, tr(" без минусов!") if minus == 0 else "!"]
		body += tr("\nПолные итоги появятся в «Играх» после окончания партии.") if free else tr("\nОставайтесь за столом до конца финала, чтобы увидеть полные итоги и сохранить место.")
		_log.info("place_decided", {"place": place, "deal": deal_no})
	watch_dialog.open_dialog(title, body, "Наблюдать за столом", LEAVE_FREE if free else "")
	if place == 1:
		sfx.play(sfx.cues.win)


## The watch dialog's text after the own exit: no «−0».
static func out_dialog_text(minus: int) -> String:
	if minus > 0:
		return TranslationServer.translate("Карты закончились. Минусы: −%d. Дождитесь конца раздачи.") % minus
	return "Карты закончились. Дождитесь конца раздачи."


func _deal_one(dealing: bool) -> void:
	if not dealing:
		_glow_deck()
	_show_deck(_shown_deck - 1)


## A short soft white light around the deck while a refill leaves it; each call keeps it on for
## `deck_light_sec` more, then it fades.
func _glow_deck() -> void:
	if deck_light == null or deck_stack.count <= 0:
		return
	var height := deck_stack.card_size.y * deck_stack.get_global_transform().get_scale().y
	deck_light.fit_cards(deck_stack.pack_rect_global(), height)
	deck_light.illuminate(deck_light_power)
	_deck_glow += 1
	var mine := _deck_glow
	await get_tree().create_timer(deck_light_sec).timeout
	if mine == _deck_glow and is_inside_tree():
		deck_light.illuminate(0.0)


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


## Out of the tournament = «—», unless a bot still plays out the cards left by a surrender.
func _show_own_counts(cards: int, minus: int) -> void:
	var alive := bool(_view.seat(_view.own_seat()).get("alive", true))
	if _view.own_seat() < 0 or (not alive and cards == 0):
		return
	_stop_own_count_glow()
	hand_head_label.text = str(cards)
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


## The own bonus of the move just shown: a flash above the hand, never waited for.
func _show_award(e: Dictionary) -> void:
	var no := int(e.get("no", 0))
	if _award_seen[0] == _award_game and no <= int(_award_seen[1]):
		return
	_award_seen = [_award_game, no]
	var items := AwardSet.paid(e.get("awards"))
	_log.info("award", {"no": no, "coins": AwardSet.total(items)})
	var room := minf(award_fx.design_height, hand_frame.size.y * award_room)
	var center := Vector2(hand_frame.get_global_rect().get_center().x, 0.0)
	var hand_top := _hand_top if _hand_top > 0.0 else hand_frame.global_position.y
	var free := hand_top - trick.cards_bottom_global()
	if free > award_fx.least_height():
		room = minf(room, free)
		center.y = hand_top - free * 0.5
	else:
		center.y = hand_top - award_fx.least_height() * 0.5
	if _landscape():
		# The pile reaches down to the hand here: the free cloth is at its right.
		var board := trick.get_global_rect()
		center = Vector2(lerpf(board.get_center().x, board.end.x, award_side_wide), board.get_center().y)
	award_fx.play(items, center, room, own_plate.get_global_rect().get_center())


func _on_award_chip(index: int, last: bool) -> void:
	sfx.play(sfx.cues.award_landed, index)
	if last:
		_show_own_bonus()


func _show_own_bonus() -> void:
	var bonus := int(_view.data.get("bonus", 0)) if _view.phase() == "playing" else 0
	own_bonus_badge.visible = bonus > 0
	own_bonus_label.text = "+%d" % bonus


func _show_own_minus(minus: int) -> void:
	own_minus_badge.visible = minus > 0
	own_minus_label.text = "−%d" % minus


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


## The spark meets the lower arc of the gold rim, clear of faces and penalty badges.
func _turn_anchor(seat: int, other: int) -> Vector2:
	var node: TableSeat = _seat_nodes.get(seat)
	if node == null:
		return _place_of(seat)
	var face := node.portrait_rect_global()
	var center := face.get_center()
	var side := signf(_place_of(other).x - center.x)
	var direction := Vector2(side, 0.85 if _seat_nodes.has(other) else 1.2).normalized()
	return center + direction * minf(face.size.x, face.size.y) * 0.5


func _place_of(seat: int) -> Vector2:
	if seat == _view.own_seat():
		return hand.global_center()
	var node: TableSeat = _seat_nodes.get(seat)
	return node.center_global() if node != null else trick.center_global()


# ------------------------------------------------------------------ reactions

## The one-scroll sheet over the chat button: frequent rows by real use, the catalog below them.
func _open_reactions() -> void:
	menu_dialog.close()
	reaction_aim.cancel()
	reaction_usage.ensure_loaded()
	reactions_sheet.open_sheet(reaction_usage.top_icons(_may_react), reaction_usage.top_phrases(_may_react), func() -> Rect2:
		return reactions_button.get_global_rect() if reactions_button.is_visible_in_tree() else Rect2(), profile.owns, reaction_usage)


## Free, or earned by the account that plays now.
func _may_react(key: String) -> bool:
	return reaction_set.is_open(key, profile.owns)


func _fill_quick_side() -> void:
	if profile.user_id != _reaction_user or not profile.signed_in:
		_reaction_user = profile.user_id
		reactions_sheet.hide()
		reaction_aim.cancel()
	reaction_usage.ensure_loaded()
	quick_side.setup(reaction_usage.top_icons(_may_react), reaction_usage.top_phrases(_may_react), reaction_set)


## A chip of the side panel: an emotion or a phrase goes out, a throw is aimed first.
func _on_quick_pick(kind: String, id: int) -> void:
	if kind == "throw":
		_start_aim(id)
	else:
		_send_reaction(kind, id, -1)


## Throw `id` was picked: rings over the opponents' portraits until one is tapped.
func _start_aim(id: int) -> void:
	var look := reaction_set.throw_look(id)
	var targets := _aim_targets()
	if look == null or targets.is_empty():
		return
	_aim_id = id
	reaction_aim.start(look.icon, targets, own_plate.get_global_rect())
	_log.info("aim_start", {"id": id, "targets": targets.size()})


## Opponents a throw may hit: {seat: portrait rect}.
func _aim_targets() -> Dictionary:
	var out := {}
	for seat in _seat_nodes:
		var node: TableSeat = _seat_nodes[seat]
		if node.is_visible_in_tree():
			out[seat] = node.portrait_rect_global()
	return out


func _refresh_aim() -> void:
	if reaction_aim.aiming():
		reaction_aim.retarget(_aim_targets())


func _send_reaction(kind: String, id: int, target: int) -> void:
	if not _may_react(ReactionUsage.key(kind, id)):
		return # The account has changed under an open window.
	var now := Time.get_ticks_msec() / 1000.0
	_sent = _sent.filter(func(t: float) -> bool: return now - t < reaction_set.window_sec)
	if (not _sent.is_empty() and now - _sent.back() < reaction_set.gap_sec) or _sent.size() >= reaction_set.max_in_window:
		online_events.ev_toast.emit(MatchOps.error_text("reaction_rate"))
		return
	_sent.append(now)
	reaction_usage.record(kind, id)
	_fill_quick_side()
	_log.info("reaction_send", {"kind": kind, "id": id, "target": target})
	match_events.ev_intent.emit(MatchOps.REACT, {"kind": kind, "id": id, "target": target})


## The server's echo of a reaction (also of the local player's own): shown at the author's place.
func _on_reaction(data: Dictionary) -> void:
	var seat := int(data.get("seat", -1))
	var kind := str(data.get("kind", ""))
	var id := int(data.get("id", 0))
	var target := int(data.get("target", -1))
	var author := _view.seat(seat)
	if author.is_empty() or _muted.has(str(author.get("id", ""))):
		return
	_log.info("reaction_show", {"seat": seat, "kind": kind, "id": id, "target": target})
	match kind:
		"emoji":
			_pop_emoji(seat, reaction_set.icon(kind, id), reaction_set.medals.get(id))
		"phrase":
			_show_bubble(seat, reaction_set.text(kind, id), null)
		"throw":
			_throw(seat, target, id)


## A throw across the table; only a negative throw makes the target flinch when it lands (`_on_throw_hit`).
func _throw(seat: int, target: int, id: int) -> void:
	reaction_fx.throw_at(_reaction_body(seat), _reaction_body(target), reaction_set.throw_look(id), id, target)


func _on_throw_hit(id: int, target: int) -> void:
	var look := reaction_set.throw_look(id)
	if look == null or look.category != ThrowLook.Category.NEGATIVE:
		return
	var node: TableSeat = _seat_nodes.get(target)
	var body: Control = node.portrait if node != null else (own_plate if _is_own_place(target) else null)
	if body != null:
		motion.shake(body, reaction_fx.feel().hit_shake_px)


## Emotions sound by `ReactionFx.ev_emoji_popped` (`_connect_sounds`).
func _pop_emoji(seat: int, icon: Texture2D, alive: PackedScene = null) -> void:
	reaction_fx.pop_emoji(_reaction_face(seat), icon, alive)


## A phrase over the seat: an opponent's own bubble, or the bubble over the own plate (that one
## sounds by `ReactionFx.ev_said`).
func _show_bubble(seat: int, text: String, icon: Texture2D) -> void:
	var node: TableSeat = _seat_nodes.get(seat)
	if node != null:
		node.show_reaction(text, icon)
		sfx.play(sfx.cues.reaction)
	elif _is_own_place(seat):
		reaction_fx.say(own_plate.get_global_rect(), text)
	else:
		reaction_fx.say(bench.face_rect(seat), text)


## The local player's place at the bottom (also of a watcher: the seat they left).
func _is_own_place(seat: int) -> bool:
	return seat >= 0 and seat == _view.own_seat() and not _seat_nodes.has(seat)


## Where an emotion pops: an opponent's portrait, or the room over the own plate.
func _reaction_face(seat: int) -> Rect2:
	var node: TableSeat = _seat_nodes.get(seat)
	if node != null:
		return node.portrait_rect_global()
	if not _is_own_place(seat):
		return bench.face_rect(seat)
	var plate := own_plate.get_global_rect()
	var side := reaction_face_px
	var x := maxf(0.0, plate.get_center().x - side * 0.5)
	return Rect2(Vector2(x, plate.position.y - reaction_face_gap - side), Vector2(side, side))


## What a throw leaves from and lands on: an opponent's portrait, or the own plate.
func _reaction_body(seat: int) -> Rect2:
	var node: TableSeat = _seat_nodes.get(seat)
	if node != null:
		return node.portrait_rect_global()
	return own_plate.get_global_rect() if _is_own_place(seat) else bench.face_rect(seat)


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
		var seat := int(e.get("seat", -1))
		var who := _view.seat_name(seat)
		match str(e.get("t", "")):
			"deal":
				out.append(tr("— Раздача %d —") % int(e.get("count", 0)))
			"play":
				var claim := Cards.claim_text(int(e.get("rank", 0)), int(e.get("count", 0)))
				var deed := _deed(seat, tr("объявляет"), tr("объявляете")) if bool(e.get("open", false)) else _deed(seat, tr("переводит"), tr("переводите"))
				out.append("%s: %s" % [deed, claim])
			"reveal":
				var loser := int(e.get("loser", -1))
				out.append("%s %s · %s · %s" % [_deed(seat, tr("открывает"), tr("открываете")), Cards.label(Cards.rank_of(int(e.get("card", 0)))),
					tr("правда") if bool(e.get("truth", false)) else tr("блеф"),
					tr("стопку забираете вы") if loser == _view.me() else tr("стопку забирает %s") % _view.seat_name(loser)])
			"four":
				out.append(tr("%s · четвёрка %s → −1") % [who, Cards.plural(int(e.get("rank", 0)))])
			"out":
				out.append(tr("%s · карт не осталось") % who)
			"eliminated":
				out.append(_deed(seat, tr("выбывает из серии"), tr("выбываете из серии")))
			"surrender":
				out.append(_deed(seat, tr("сдаётся"), tr("сдаётесь")))
	return out


## «Ира открывает», but «Вы открываете».
func _deed(seat: int, verb: String, own_verb: String) -> String:
	return "%s %s" % [_view.seat_name(seat), own_verb if seat == _view.me() else verb]


func _open_player(seat: int) -> void:
	var s := _view.seat(seat)
	if s.is_empty():
		return
	_card_seat = seat
	_card_id = str(s.get("id", ""))
	# My former seat (I only watch): there is nobody to befriend or to silence.
	var own := seat == _view.own_seat()
	var friend := not own and not _view.is_lesson() and not bool(s.get("bot", false))
	club_card.set_actions(friend, not own, not own and _view.kind() == "public")
	club_card.set_relation(_relations.get(_card_id, ClubCard.UNKNOWN), _asking.has(_card_id))
	club_card.set_muted(_muted.has(_card_id))
	_refresh_card()
	club_card.open_card()
	if friend and not _asking.has(_card_id):
		online_events.ev_load_relation.emit(_card_id, _new_relation_ask(_card_id))
	_log.info("card_open", {"seat": seat})


## The open card follows the table; another player on that seat, or no game any more, takes it away.
func _refresh_card() -> void:
	if _card_id.is_empty():
		return
	var s := _view.seat(_card_seat)
	if str(s.get("id", "")) != _card_id or _view.phase() != "playing":
		club_card.close()
		return
	var player := {"cups": s.get("cups", {}), "name": s.get("name", ""), "avatar": s.get("avatar", 0), "cards": s.get("cards", 0),
		"minus": (s.get("minus", []) as Array).size(),
		"title": PlayerProfile.title_name(str(s.get("title", ""))), "level": s.get("level", 0)}
	if s.has("respect"):
		player["respect"] = s["respect"]
	club_card.show_player(player)


func _toggle_mute() -> void:
	if _muted.has(_card_id):
		_muted.erase(_card_id)
	else:
		_muted.append(_card_id)
	club_card.set_muted(_muted.has(_card_id))
	_log.info("card_mute", {"seat": _card_seat, "off": _muted.has(_card_id)})


func _add_friend() -> void:
	if _card_id.is_empty() or _asking.has(_card_id):
		return
	_asking[_card_id] = true
	# What was asked before the request may arrive after its answer: it no longer counts.
	_new_relation_ask(_card_id)
	club_card.set_relation(club_card.relation, true)
	online_events.ev_add_friend.emit(_card_id)


## A new question about this player's relation; the answers to the earlier ones are dropped.
func _new_relation_ask(user_id: String) -> int:
	_relation_asks += 1
	_relation_ask[user_id] = _relation_asks
	return _relation_asks


func _on_relation(user_id: String, state: String, ask: int) -> void:
	if ask != _relation_ask.get(user_id, -1):
		_log.debug("relation_stale", {"ask": ask})
		return
	_relation_ask.erase(user_id)
	# A request on its way knows better, its answer comes next.
	if state.is_empty() or _asking.has(user_id):
		return
	_relations[user_id] = state
	if user_id == _card_id:
		club_card.set_relation(state)


func _on_friend_answer(user_id: String, state: String) -> void:
	if not _asking.erase(user_id):
		return
	_new_relation_ask(user_id)
	if not state.is_empty():
		_relations[user_id] = state
	if user_id == _card_id:
		club_card.set_relation(_relations.get(user_id, ClubCard.UNKNOWN))
	if state.is_empty():
		online_events.ev_toast.emit("Не получилось. Попробуйте ещё раз")


func _open_menu() -> void:
	menu_leave.text = "Сдаться" if table_view.leave_cost() == "surrender" else "Покинуть стол"
	menu_reactions.visible = not table_view.is_watching()
	menu_dialog.open_dialog("Меню стола")


## The server says what leaving costs right now (`table_view`: the newest view, not the one on screen).
## Confirmed unless the player has nothing left at stake: a watcher, or a quick game with the cards gone.
func _open_leave() -> void:
	menu_dialog.close()
	var v := table_view
	var chips := v.kind() == "public"
	if v.is_lesson():
		leave_dialog.open_dialog("Покинуть стол?", "Учебную раздачу можно пройти позже из аккаунта.", "Остаться", "Покинуть стол")
	elif v.leave_cost() == "surrender":
		leave_dialog.open_dialog("Сдаться?", tr("Вы сразу вылетите из турнира: последнее место среди оставшихся%s.%s")
			% [tr(" и без приза") if chips else "", tr(" Взнос сгорит.") if v.fee() > 0 else ""], tr("Остаться"), tr("Сдаться"))
	elif v.leave_cost() == "forfeit":
		leave_dialog.open_dialog("Покинуть стол?", tr("Бот доиграет за вас. Место появится в «Играх»%s.")
			% (tr(", но фишек за него не будет") if chips else ""), tr("Остаться"), tr("Покинуть стол"))
	elif v.mode() == "series" and v.me() >= 0:
		leave_dialog.open_dialog("Покинуть стол?", tr("Вы уже выбыли. Место%s сохранится, итог турнира появится в «Играх».")
			% (tr(" и приз") if chips else ""), tr("Остаться"), tr("Покинуть стол"))
	else:
		_leave_table()


func _leave_table() -> void:
	leave_dialog.close()
	_log.info("leave", {"phase": _view.phase(), "cost": table_view.leave_cost()})
	var window := "friends" if _view.kind() == "friends" else ""
	match_events.ev_leave.emit("games" if _view.is_watching() else window)


func _round_title() -> String:
	var out: Array = _view.result().get("out", [])
	var title := tr("Вы выбыли") if out.has(float(_view.me())) or out.has(_view.me()) else tr("Раздача %d") % int(_view.data.get("deal_no", 0))
	if not _view.is_in_game() and not out.has(float(_view.me())):
		title = tr("Наблюдение · раздача %d") % int(_view.data.get("deal_no", 0))
	if _view.kind() == "public" and _view.is_in_game():
		title = tr("Вы в финале")
	return tr("%s · дальше через %d с") % [title, int(ceilf(_next_left))]


func _open_round() -> void:
	var v := _view
	var res := v.result()
	_next_left = float(v.data.get("next_left", 0))
	for child in round_list.get_children():
		child.queue_free()
	var standings: Array = res.get("standings", [])
	var out: Array = res.get("out", [])
	var faces := %Finalists as HBoxContainer
	faces.visible = v.kind() == "public"
	if faces.visible:
		for face in faces.get_children():
			face.hide()
		var count := 0
		for item in standings:
			var id := int(item.seat)
			if not v.seat(id).get("alive", false) or count >= 4:
				continue
			var avatar := faces.get_child(count) as Avatar
			avatar.avatar_id = int(v.seat(id).get("avatar", 0))
			avatar.ring = id == v.me()
			avatar.show()
			avatar.modulate.a = 0.0
			create_tween().tween_property(avatar, "modulate:a", 1.0, 0.23).set_delay(0.07 * count)
			count += 1
	for i in standings.size():
		var s: Dictionary = standings[i]
		var seat := int(s.get("seat", -1))
		var line := line_scene.instantiate() as ListLine
		round_list.add_child(line)
		var fate := ""
		if out.has(float(seat)) or out.has(seat):
			fate = tr(" · выбыл")
		elif not bool(v.seat(seat).get("alive", true)):
			fate = tr(" · сдался")
		line.setup("%d. %s" % [i + 1, v.seat_name(seat)], "−%d%s" % [int(s.get("minus", 0)), fate])
	var alive := v.is_in_game()
	var is_ready := bool(v.seat(v.me()).get("ready", false))
	var deal_no := int(v.data.get("deal_no", 0))
	var primary := "Следующая раздача"
	if not alive:
		primary = "Наблюдать за следующей раздачей"
	elif is_ready or _round_ready_sent == deal_no:
		primary = "Ждём остальных…"
	var summary := "Все номиналы собраны. Выбывают игроки с наибольшим числом минусов."
	if out.is_empty():
		summary = "Минусов поровну. Все остаются за столом."
	if v.kind() == "public":
		summary = "При равных минусах выше тот, кто раньше сбросил карты."
		if not alive:
			primary = "Смотреть финал"
		elif not is_ready and _round_ready_sent != deal_no:
			primary = "В финал"
	round_dialog.open_dialog(_round_title(), summary, primary, LEAVE_FREE if not alive else "")
	round_dialog.primary_button.disabled = alive and (is_ready or _round_ready_sent == deal_no)


func _on_round_primary() -> void:
	var v := _view
	if v.is_in_game():
		_round_ready_sent = int(v.data.get("deal_no", 0))
		match_events.ev_intent.emit(MatchOps.NEXT, {})
		round_dialog.primary_button.disabled = true
		round_dialog.primary_button.text = "Ждём остальных…"
	else:
		round_dialog.hide()


# ------------------------------------------------------------------ misc

func _on_error(code: String) -> void:
	_pending_pick = -1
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
		club_card.close()
		offline_dialog.open_dialog("Связь потеряна", tr("Возвращаемся к столу.") + ("" if _view.is_watching() else tr(" Пока вас нет, за вас ходит бот.")))


func _update_wide() -> void:
	if side_left.visible:
		_render_side()
