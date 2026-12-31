extends IScene

## Lobby context (concept/design «Главная» and its windows): club hall, tournaments (free and the
## club of professionals), friends & companies, last games, room code, leaderboard, account. Windows go through
## one WindowStackManager; every request leaves through OnlineEvents (tables, rooms and data live in App/Online).
## Payload: {"window": "tournaments" | "friends" | "games" | ""} opens that window (e.g. after a cancelled search).

const SeasonDialog = preload("res://src/game/scenes/lobby/leaders/season_dialog.gd")
@onready var season_dialog: SeasonDialog = $SeasonDialog
var _season_shown := ""

const GiftPreview = preload("res://src/game/scenes/lobby/dev/gift_preview.gd")

@export var online_events: OnlineEvents
@export var profile: PlayerProfile
@export var notices: Notices
@export var log_settings: LogSettings
@export var root_events: RootEvents
@export var app_bar: AppBar
@export var window_stack: WindowStackManager
@export var home_window: HomeWindow
@export var tournaments_window: TournamentsWindow
@export var friends_window: FriendsWindow
@export var games_window: GamesWindow
@export var join_window: JoinWindow
@export var leaders_window: LeadersWindow
@export var account_window: AccountWindow
## «Путь игрока»: covers the whole lobby, opened from the account.
@export var path_window: PathWindow
## Everything of the lobby but its dialogs: hidden while a finished game is open over it.
@export var content: Control
## Results waiting in «Игры», on the button of the dock.
@export var unseen_badge: Label
## How much the badge swells when its number grows, and for how long.
@export var badge_pop_scale: float = 1.3
@export var badge_pop_sec: float = 0.36
@export var fee_dialog: ModalDialog
@export var company_dialog: ModalDialog
@export var company_name_edit: LineEdit
@export var delete_dialog: ModalDialog
## Name of the player: asked once after the first sign-in, changed from «Аккаунт».
@export var name_dialog: ModalDialog
@export var title_dialog: TitleDialog
@export var gift_dialog: GiftDialog
@export var avatar_dialog: AvatarDialog
## «Новые награды»: rewards of levels passed earlier that no window has shown yet.
@export var reward_show: RewardShow
## They are told this long after the menu has come to rest.
@export var rewards_delay_sec: float = 0.8
@export var name_edit: LineEdit
@export var name_random_button: Button
@export var name_error: Label
## Sound settings: the gear first in the top bar opens the shared dialog (not on the window stack).
@export var settings_button: SettingsButton
@export var settings_dialog: SettingsDialog
@export_group("Dev")
@export var platform_caps: PlatformCaps
## The wrench beside the gear: only in a dev build and only while the server runs with its dev flag.
@export var dev_button: Button
@export var dev_dialog: DevDialog
@export_group("")
## What this device has already shown of «Контракты дня» (`ContractMarks`).
@export var marks_path: String = "user://contracts.cfg"
@export_group("Welcome")
## Seconds between Masha's greeting and her question over the cards.
@export var question_delay: float = 0.45
## Seconds from the welcome showing to «Открой любую карту», only if no card was opened by then.
@export var prompt_delay: float = 5.0
## Fade-in of the lesson offer after the flip.
@export var offer_fade_sec: float = 0.24

var _listener := EventListener.new()
var _log: LogChannel
## The first-sign-in name question was shown in this lobby (it does not come back on every profile update).
var _name_asked: bool = false
## «Играть вчетвером» after the lesson: a four-seat quick game starts once, after the name is saved.
var _autoplay_quick: bool = false
var _pending_fee: int = 0
var _pending_seats: int = 0
var _pending_members: Array = []
var _badge_pop: Tween
const LIVE_TABLE := preload("res://src/game/scenes/lobby/live_table.tscn")
@onready var live_tables: VBoxContainer = $Column/Frame/Windows/Home/Scroll/Box/LiveTables
@onready var _table_refresh: Timer = $Column/Frame/Windows/Home/Scroll/Box/LiveTables/Refresh
var _tables: Array = []

@onready var online_badge: Label = $Column/Frame/Dock/Friends/Online
const CompanyControls := preload("res://src/game/scenes/lobby/company_controls.gd")
@onready var company_controls: CompanyControls = $ManageCompany/Center/Panel/Box/Content/Controls
@onready var requests_badge: Label = $Column/Frame/Dock/Friends/Requests
var _rewards_wait: Tween
var _offered_to: String = ""
## A table is being looked for: the menu is about to go away.
var _finding: bool = false
## Level before the dev command on its way.
var _gift_preview: GiftPreview
var _preview_owner := ""
var _dev_level: int = 0


var _declined := false
@onready var _welcome: Control = $Welcome
@onready var _offer: Control = $Welcome/Box/Offer
@onready var _backdrop: WelcomeBackdrop = $Welcome/Backdrop
@onready var _challenge: FirstIntro = $Welcome/Box/Hero/Challenge
@onready var _title_box: ComicBox = $Welcome/Box/Title
@onready var _prompt_box: ComicBox = $Welcome/Box/Prompt/Box
@onready var _invite_box: ComicBox = $Welcome/Box/Hero/Invite


var _shelf_keys: Array[String] = []
var _editing_shelf := false
var _profile_owner := ""
var _picks: Array[String] = []


func initialize(data: Dictionary) -> void:
	_offered_to = ""
	_log = LogChannel.new("lobby", log_settings)
	var destinations: Array[Control] = [home_window, games_window, leaders_window, friends_window]
	var dock := get_node("Column/Frame/Dock")
	for i in destinations.size():
		var destination := destinations[i]
		var button := dock.get_child(i) as Button
		_listener.add(button.pressed, func() -> void:
			window_stack.open_stacked_window(home_window)
			if destination != home_window:
				window_stack.open_stacked_window(destination)
		)
		_listener.add(destination.visibility_changed, func() -> void:
			button.set_pressed_no_signal(destination.visible)
		)
		button.set_pressed_no_signal(destination.visible)
	_listener.add(profile.changed, _on_profile_changed)
	_listener.add(home_window.contracts_row.contracts.changed, _greet_contracts)
	_listener.add(settings_button.pressed, _open_settings)
	_listener.add(settings_dialog.ev_closed, func() -> void: _log.info("settings_close", settings_dialog.levels_summary()))
	_listener.add(dev_button.pressed, func() -> void: dev_dialog.open_tools(profile))
	_listener.add(leaders_window.ev_prize, season_dialog.forecast)
	_listener.add(season_dialog.ev_seen, func(owner: String, season: int) -> void:
		if owner == profile.user_id:
			if int(profile.season_envelope.get("season", 0)) == season:
				profile.season_envelope = {}
			online_events.ev_season_seen.emit(owner, season))
	_listener.add(dev_dialog.ev_preview_season, func(index: int) -> void:
		if profile.dev_tools and dev_dialog.visible:
			dev_dialog.close()
			var top: int = [1, 5, 10, 20, 35, 50][index]
			season_dialog.present({"season":2, "rank":top, "top":top, "chips":[5000,2500,1500,800,400,200][index], "king":index == 0}, profile.user_id, true))
	_listener.add(dev_dialog.ev_preview_gift, _preview_gift)
	_listener.add(dev_dialog.ev_command, _on_dev_command)
	_listener.add(online_events.ev_dev_answer, _on_dev_answer)
	_listener.add(app_bar.ev_home, func() -> void: window_stack.open_stacked_window(home_window))
	_listener.add(home_window.ev_lesson, _start_lesson)
	_listener.add(gift_dialog.ev_closed, _offer_rewards)
	_listener.add(home_window.ev_open_club_gift, func() -> void:
		if _is_quiet():
			gift_dialog.open_gift(app_bar.balance_label))
	_listener.add(home_window.ev_plaque, _open_from_plaque)
	_listener.add(home_window.visibility_changed, _tell_news)
	_listener.add(notices.ev_pushed, _tell_news)
	_listener.add(games_window.visibility_changed, _tell_news)
	_listener.add(_challenge.ev_revealed, _offer_lesson)
	_listener.add(_challenge.ev_picked, _prompt_box.drop)
	_listener.add(_challenge.ev_picked, _backdrop.calm)
	_listener.add(_challenge.item_rect_changed, _fit_backdrop)
	_listener.add(_challenge.fan.item_rect_changed, _fit_backdrop)
	_listener.add($Welcome/Box/Hero.item_rect_changed, _fit_backdrop)
	_listener.add(_welcome.visibility_changed, _play_welcome)
	_listener.add(_offer.get_node("Play").pressed, _start_lesson)
	_listener.add($Welcome/Box/SkipSlot/Skip.pressed, _decline_lesson)
	_listener.add(settings_dialog.ev_primary, func() -> void:
		settings_dialog.close()
		_start_lesson())
	_listener.add(home_window.ev_play, _on_play)
	_listener.add(tournaments_window.ev_play, _on_play)
	_listener.add(tournaments_window.ev_fee_chosen, _on_fee_chosen)
	_listener.add(fee_dialog.ev_primary, _on_fee_confirmed)
	_listener.add(fee_dialog.ev_secondary, fee_dialog.close)
	_listener.add(friends_window.ev_refresh, func() -> void: online_events.ev_load_social.emit())
	_listener.add(friends_window.ev_create_room, func(ids: Array) -> void: online_events.ev_create_room.emit(ids))
	_listener.add(friends_window.ev_open_company, func(id: String) -> void: online_events.ev_open_company.emit(id))
	_listener.add(friends_window.ev_add_friend, func(id: String) -> void: online_events.ev_add_friend.emit(id))
	_listener.add(friends_window.ev_gather_company, func(id: String, ids: Array) -> void: online_events.ev_gather_company.emit(id, ids))
	company_controls.bind_dialog($ManageCompany)
	_listener.add(friends_window.ev_manage_company, func(company: Dictionary, social: Dictionary) -> void:
		company_controls.open(company, social, profile.user_id))
	_listener.add(company_controls.ev_edit, func(request: Dictionary) -> void: online_events.ev_edit_company.emit(request))
	_listener.add(friends_window.ev_new_company, _on_new_company)
	_listener.add(company_dialog.ev_primary, _on_company_confirmed)
	_listener.add(company_dialog.ev_secondary, company_dialog.close)
	_listener.add(games_window.ev_refresh, func() -> void: online_events.ev_load_games.emit())
	_listener.add(games_window.ev_open, func(id: String) -> void: online_events.ev_open_game.emit(id))
	_listener.add(games_window.ev_result, _open_record)
	_listener.add(online_events.ev_games, games_window.setup)
	_listener.add(online_events.ev_game_finished, _on_game_finished)
	_listener.add(join_window.ev_join, func(code: String) -> void: online_events.ev_join_room.emit(code))
	_listener.add(leaders_window.ev_request, func(board: String, scope: String) -> void: online_events.ev_load_leaders.emit(board, scope))
	_listener.add(leaders_window.ev_tournaments, _open_tournaments)
	# «Мой профиль» has its own header with the balances: no second bar over it.
	_listener.add(account_window.visibility_changed, _show_bar)
	_listener.add(tournaments_window.visibility_changed, _show_bar)
	_show_bar()
	_listener.add(%PassPanel.ev_equip, online_events.ev_equip.emit)
	_listener.add(%PassPanel.ev_magician, func() -> void: online_events.ev_set_avatar.emit(1001, RefCounted.new()))
	_listener.add(account_window.ev_title, func() -> void: title_dialog.open_titles(profile))
	_listener.add(account_window.ev_club_bonus, func() -> void:
		online_events.ev_toast.emit(tr("Подарки, контракты и мастерство · +%d%%") % profile.club_bonus))
	_listener.add(account_window.ev_path, func() -> void: window_stack.open_stacked_window(path_window))
	_listener.add(path_window.back.pressed, window_stack.close_stacked_window)
	_listener.add(path_window.ev_play, _play_from_path)
	_listener.add(title_dialog.ev_chosen, func(id: String) -> void: online_events.ev_set_title.emit(id))
	_listener.add(online_events.ev_title_saved, title_dialog.close)
	_listener.add(account_window.ev_avatar, func() -> void: avatar_dialog.open_avatars(profile))
	_listener.add(avatar_dialog.ev_chosen, online_events.ev_set_avatar.emit)
	_listener.add(online_events.ev_avatar_saved, avatar_dialog.saved)
	_listener.add(online_events.ev_avatar_failed, _on_avatar_failed)
	_listener.add(online_events.ev_find_table, func(_mode: String, _size: int, _fee: int) -> void: _finding = true)
	_listener.add(online_events.ev_find_failed, func() -> void:
		_finding = false
		_offer_rewards())
	reward_show.setup(profile, online_events)
	path_window.setup(profile, online_events)
	_listener.add(reward_show.ev_closed, _on_profile_changed)
	_listener.add(home_window.visibility_changed, _offer_rewards)
	for child in get_children():
		if child is ModalDialog:
			_listener.add(child.ev_closed, _offer_rewards)
	_listener.add(online_events.ev_title_failed, _on_title_failed)
	_listener.add(online_events.ev_friend_answer, _on_friend_answer)
	_listener.add(account_window.ev_rename, func() -> void: _open_name_dialog(false))
	_listener.add(name_dialog.ev_primary, _on_name_confirmed)
	_listener.add(name_edit.text_submitted, func(_text: String) -> void: _on_name_confirmed())
	_listener.add(name_edit.text_changed, func(_text: String) -> void: name_error.hide())
	_listener.add(name_random_button.pressed, func() -> void: online_events.ev_suggest_name.emit())
	_listener.add(online_events.ev_name_suggested, _on_name_suggested)
	_listener.add(online_events.ev_name_saved, _on_name_saved)
	_listener.add(online_events.ev_name_failed, _show_name_error)
	_listener.add(account_window.ev_settings, _open_settings)
	_listener.add(account_window.ev_link, _open_link)
	_listener.add(account_window.ev_collection, _open_collection)
	_listener.add(account_window.ev_trophies, _open_trophies)
	_listener.add(%TrophyDialog.ev_primary, _edit_trophies)
	_listener.add(settings_dialog.ev_secondary, func() -> void:
		settings_dialog.close()
		%AccountDialog.open_dialog("Аккаунт", profile.provider_title(), "Привязать аккаунт" if profile.provider == "guest" else "", "Удалить аккаунт"))
	_listener.add(%AccountDialog.ev_primary, _open_link)
	for provider in %LinkDialog.content.get_children():
		_listener.add(provider.pressed, _link_provider.bind(provider.text))
	_listener.add(%AccountDialog.ev_secondary, func() -> void:
		%AccountDialog.close()
		delete_dialog.open_dialog("Удалить аккаунт?", "Профиль, фишки и друзья удалятся без возможности восстановления. Начнётся новый гостевой профиль.", "Удалить навсегда", "Оставить"))
	_listener.add(delete_dialog.ev_primary, _on_delete_confirmed)
	_listener.add(delete_dialog.ev_secondary, delete_dialog.close)
	_listener.add(online_events.ev_status, home_window.set_status)
	_listener.add(online_events.ev_leaders, leaders_window.setup)
	_listener.add(online_events.ev_social, _show_social)
	_listener.add(_table_refresh.timeout, func() -> void:
		if profile.signed_in and home_window.is_visible_in_tree() and not _finding:
			online_events.ev_load_social.emit())
	_listener.add(online_events.ev_friend_presence, func(id: String, connected: bool) -> void:
		friends_window.set_presence(id, connected)
		_show_requests())
	_listener.add(online_events.ev_social_changed, func() -> void: online_events.ev_load_social.emit())
	_listener.add(online_events.ev_account_deleted, _on_account_deleted)
	_listener.add(name_dialog.ev_closed, func() -> void: _autoplay_quick = false)
	var window := str(data.get("window", ""))
	_autoplay_quick = window == "lesson_quick"
	_on_profile_changed()
	online_events.ev_refresh_profile.emit()
	if window != "friends" and profile.signed_in:
		online_events.ev_load_social.emit()
	if window == "tournaments":
		window_stack.open_stacked_window(tournaments_window)
	elif window == "friends":
		window_stack.open_stacked_window(friends_window)
	elif window == "games":
		window_stack.open_stacked_window(games_window)
	_log.info("open", {"window": window, "balance": profile.balance})


func deinit() -> void:
	_table_refresh.stop()
	_listener.deinit()
	if _rewards_wait != null:
		_rewards_wait.kill()
	super.deinit()


## A finished game opens over the lobby (App/Lobby/Record): the list and its scroll stay as they are.
func _open_record(record: GameRecord) -> void:
	_log.info("record", {"game": record.data.get("id", ""), "unseen": record.is_unseen()})
	add_event("ev.open_record", {"record": record.data.duplicate(true)})


func on_event(event_name: String, data: Dictionary) -> void:
	if event_name == "ev.open_record":
		_set_content_shown(false)
	elif event_name == "ev.close_record":
		_set_content_shown(true)
		_on_record_closed(str(data.get("window", "")), int(data.get("fee", 0)), int(data.get("size", 0)))
		# What the profile asked for meanwhile (the name question) waited for the result to close.
		_on_profile_changed()
	elif event_name == "ev.open_contracts":
		_set_content_shown(false)
	elif event_name == "ev.close_contracts":
		_set_content_shown(true)
		if data.get("play", false):
			home_window.point_at_tables()
		_on_profile_changed()


## Hidden windows must not take «Назад» from the result above them.
func _set_content_shown(shown: bool) -> void:
	content.visible = shown
	window_stack.set_process_input(shown)


func _on_record_closed(window: String, fee: int, size: int) -> void:
	if window.is_empty():
		online_events.ev_load_games.emit()
		return
	window_stack.open_stacked_window(home_window)
	if window == "friends":
		window_stack.open_stacked_window(friends_window)
	elif window == "tournaments":
		window_stack.open_stacked_window(tournaments_window)
		if fee in profile.fees and size in profile.paid_sizes():
			_on_fee_chosen(fee, size)


## Nothing left to go back to: only a platform with a system «Назад» leaves the app then.
func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel") and content.visible and not window_stack.can_go_back():
		for child in get_children():
			if child is ModalDialog and child.visible:
				return
		if reward_show.window.visible:
			return
		root_events.ev_exit.emit()


func _show_tables(tables: Array) -> void:
	if tables == _tables:
		return
	_tables = tables.duplicate(true)
	for child in live_tables.get_children():
		if child is Button:
			live_tables.remove_child(child)
			child.queue_free()
	live_tables.visible = not tables.is_empty()
	for table: Dictionary in tables:
		var row := LIVE_TABLE.instantiate() as Button
		live_tables.add_child(row)
		var faces := row.get_node("Row/Faces")
		for i in faces.get_child_count():
			var face := faces.get_child(i) as Avatar
			face.visible = i < table.avatars.size()
			if face.visible:
				face.avatar_id = int(table.avatars[i])
		var count := "● %d/%d" % [table.seats, table.size]
		var action := "За стол" if table.join else "Смотреть"
		row.get_node("Row/Company").text = table.name
		row.get_node("Row/Count").text = count
		row.get_node("Row/Action").text = action
		row.accessibility_name = "%s %s %s" % [table.name, count, action]
		row.pressed.connect(online_events.ev_open_game.emit.bind(str(table.match_id)))


func _show_social(data: Dictionary) -> void:
	if data.get("companies", []).is_empty():
		_table_refresh.stop()
	elif _table_refresh.is_stopped():
		_table_refresh.start()
	_show_tables(data.get("tables", []))
	company_controls.check_revision(data)
	friends_window.setup(data)
	_show_requests()


func _show_requests() -> void:
	var count := friends_window.incoming
	requests_badge.visible = count > 0
	var online := friends_window.online_count
	online_badge.visible = online > 0
	online_badge.text = str(online) if online < 100 else "99+"
	requests_badge.text = str(count) if count < 100 else "99+"


func _show_unseen(count: int) -> void:
	var grown := unseen_badge.visible and count > int(unseen_badge.text) or not unseen_badge.visible and count > 0
	unseen_badge.visible = count > 0
	unseen_badge.text = str(count)
	if not grown or not is_inside_tree():
		return
	if _badge_pop != null:
		_badge_pop.kill()
	_badge_pop = create_tween().set_trans(Tween.TRANS_SINE)
	_badge_pop.tween_property(unseen_badge, "scale", Vector2.ONE * badge_pop_scale, badge_pop_sec * 0.4)
	_badge_pop.tween_property(unseen_badge, "scale", Vector2.ONE, badge_pop_sec * 0.6)


## From «Лидеры»: the tables are left behind, back leads home.
func _open_tournaments() -> void:
	window_stack.open_stacked_window(home_window)
	window_stack.open_stacked_window(tournaments_window)


## To the usual choice of a table; nothing is searched for by itself.
func _play_from_path() -> void:
	_log.info("path_play")
	window_stack.open_stacked_window(home_window)
	home_window.point_at_tables()


func _show_bar() -> void:
	app_bar.visible = not account_window.visible and not tournaments_window.visible


func _open_link() -> void:
	%AccountDialog.close()
	%LinkDialog.open_dialog("Привязать аккаунт", "Выберите способ входа")


func _link_provider(provider: String) -> void:
	%LinkDialog.close()
	online_events.ev_link_account.emit(provider)


func _open_collection() -> void:
	%PassPanel.show_inventory()
	%PassPanel.get_parent().scroll_vertical = 0
	%CollectionDialog.open_dialog("Коллекция")


func _open_trophies(editing: bool) -> void:
	_editing_shelf = editing
	_picks.assign(account_window.featured)
	var grid := %Awards as GridContainer
	for tile in grid.get_children():
		grid.remove_child(tile)
		tile.queue_free()
	grid.get_parent().scroll_vertical = 0
	_shelf_keys.assign(account_window.trophies.keys())
	for key in _shelf_keys:
		var tile := account_window.trophy_tile(key)
		grid.add_child(tile)
		tile.pressed.connect(_pick_trophy.bind(key))
	grid.get_parent().visible = grid.get_child_count() > 0
	if not grid.get_child_count():
		%TrophyDialog.open_dialog("Трофеи", "Выиграйте турнир или завершите сезон, чтобы получить первую награду.")
		return
	%TrophyDialog.open_dialog("Витрина достижений" if editing else "Трофеи", "", "Сохранить" if editing else "Изменить витрину")
	_mark_picks()


func _pick_trophy(key: String) -> void:
	if not _editing_shelf:
		_open_trophies(true)
		return
	if key in _picks:
		_picks.erase(key)
	elif _picks.size() < 3:
		_picks.append(key)
	_mark_picks()


func _mark_picks() -> void:
	for tile: Button in %Awards.get_children():
		var index := _picks.find(_shelf_keys[tile.get_index()])
		tile.theme_type_variation = &"NoirLineButton" if _editing_shelf and index >= 0 else &"NoirFlat"
		tile.disabled = _editing_shelf and index < 0 and _picks.size() == 3
		tile.modulate.a = 0.45 if tile.disabled else 1.0
	%TrophyDialog.body_label.visible = _editing_shelf
	%TrophyDialog.body_label.text = "Снимите отметку, чтобы заменить награду" if _picks.size() == 3 else "Выберите до трёх наград · %d/3" % _picks.size()
	%TrophyDialog.primary_button.disabled = _editing_shelf and _picks.is_empty()


func _edit_trophies() -> void:
	if not _editing_shelf:
		_open_trophies(true)
		return
	%TrophyDialog.close()
	online_events.ev_equip.emit("showcase", ",".join(_picks))


func _open_settings() -> void:
	settings_dialog.open_settings()
	settings_dialog.primary_button.text = "Пройти обучение"
	settings_dialog.primary_button.show()
	settings_dialog.secondary_button.text = tr("Аккаунт")
	settings_dialog.secondary_button.show()
	_log.info("settings_open", settings_dialog.levels_summary())


func _on_profile_changed() -> void:
	if season_dialog.visible and (not profile.signed_in or not season_dialog.recipient.is_empty() and season_dialog.recipient != profile.user_id):
		season_dialog.close()
	if gift_dialog.visible and (not profile.signed_in or not profile.active_match.is_empty()):
		gift_dialog.close()
	app_bar.set_balance(profile.balance)
	app_bar.set_prestige(profile.prestige)
	app_bar.set_portrait(profile.avatar)
	_show_unseen(profile.unseen_games)
	app_bar.set_level(profile.level)
	dev_button.visible = platform_caps.dev_build and profile.dev_tools
	if is_instance_valid(_gift_preview) and (not dev_button.visible or _preview_owner != profile.user_id or not profile.active_match.is_empty()):
		_gift_preview.close()
	if dev_dialog.visible:
		if dev_button.visible:
			dev_dialog.refresh(profile)
		else:
			dev_dialog.close()
	var learning := profile.signed_in and profile.completed_games < 2
	var first := learning and not profile.visited and not profile.lesson_done and not _declined and not _autoplay_quick
	# After the lesson the invitation to it gives its place to «Контракты дня».
	home_window.set_first_visit(learning and not profile.lesson_done)
	home_window.set_lesson_done(profile.lesson_done)
	_greet_contracts()
	_tell_news()
	_welcome.visible = first
	home_window.hero.modulate.a = 0.0 if first else 1.0
	home_window.set_prizes(profile)
	tournaments_window.setup(profile)
	account_window.setup(profile)
	%PassPanel.setup(profile)
	if _profile_owner != profile.user_id:
		_profile_owner = profile.user_id
		for dialog in [%AccountDialog, %LinkDialog, %TrophyDialog, %CollectionDialog, delete_dialog]:
			dialog.close()
	title_dialog.follow(profile)
	avatar_dialog.follow(profile)
	# No question and no focus from under an open result, nor over the entry fee just asked.
	if not content.visible or fee_dialog.visible or gift_dialog.visible or reward_show.is_open():
		return
	# The first invitation comes first: the name is asked after the lesson or the first game.
	if profile.signed_in and not profile.named and not _name_asked and not _declined and (not first or _autoplay_quick):
		_name_asked = true
		_open_name_dialog(true)
	elif _autoplay_quick and profile.signed_in and profile.named and not name_dialog.visible:
		_autoplay_quick = false
		_on_play("quick", 4)
	_offer_rewards()


## The menu is at rest and nothing else speaks: only then rewards may come up.
func _is_quiet() -> bool:
	if not is_inside_tree() or not content.visible or not home_window.is_visible_in_tree() or _welcome.visible or _finding or _autoplay_quick:
		return false
	if not profile.signed_in or not profile.active_match.is_empty() or reward_show.is_open():
		return false
	return not get_children().any(func(child: Node) -> bool: return child is ModalDialog and child.visible)


## Asked again after the pause: by then another player or window may be here.
func _offer_rewards() -> void:
	if _is_quiet() and not profile.season_envelope.is_empty():
		var envelope_key := "%s/%d" % [profile.user_id, profile.season_envelope.season]
		if _season_shown != envelope_key:
			_season_shown = envelope_key
			var envelope := profile.season_envelope.duplicate(true)
			envelope.king = envelope.king and profile.season_king
			season_dialog.present(envelope, profile.user_id)
			return
	if _offered_to == profile.user_id or not _is_quiet() or reward_show.waiting().is_empty() or _rewards_wait != null and _rewards_wait.is_running():
		return
	_rewards_wait = create_tween()
	_rewards_wait.tween_interval(rewards_delay_sec)
	_rewards_wait.tween_callback(func() -> void:
		if _is_quiet():
			if reward_show.show_waiting():
				_offered_to = profile.user_id)


func _open_from_plaque(target: String) -> void:
	_log.info("plaque", {"target": target})
	if target == "contracts":
		add_event("ev.open_contracts", {"from": "lobby"})
	elif target == "games":
		window_stack.open_stacked_window(games_window)


## News wait for the menu, where the plaque takes them itself. Without the plaque (before the lesson, no
## contracts on the server) they come as toasts.
func _tell_news() -> void:
	if games_window.is_visible_in_tree():
		notices.drop("games")
	if not profile.signed_in or not home_window.is_visible_in_tree() or (home_window.plaque.visible and home_window.contracts_row.visible):
		return
	var notice := notices.take()
	while not notice.is_empty():
		online_events.ev_toast.emit(notice["text"])
		notice = notices.take()


## The row comes in once per account on this device, when it can be seen.
func _greet_contracts() -> void:
	if content.visible and home_window.contracts_row.is_visible_in_tree() and home_window.contracts_row.contracts.is_ready() \
			and ContractMarks.new(marks_path).first_time(ContractMarks.MET, profile.user_id, "row"):
		home_window.contracts_row.arrive()


func _preview_gift(mode: String, day: int) -> void:
	if not dev_dialog.visible or not platform_caps.dev_build or not profile.dev_tools or day < 1 or day > 7:
		return
	_preview_owner = profile.user_id
	_gift_preview = preload("res://src/game/scenes/lobby/dev/gift_preview.tscn").instantiate() as GiftPreview
	dev_dialog.close()
	add_child(_gift_preview)
	_gift_preview.ev_closed.connect(_end_gift_preview, CONNECT_ONE_SHOT)
	_gift_preview.preview(mode, day, gift_dialog.gift, app_bar.balance_label)


func _end_gift_preview() -> void:
	_gift_preview.queue_free()
	_gift_preview = null
	if profile.user_id == _preview_owner and dev_button.visible and profile.active_match.is_empty():
		dev_dialog.open_tools(profile)


func _on_dev_command(op: String, value: int) -> void:
	_dev_level = profile.level
	_log.info("dev", {"op": op, "value": value})
	online_events.ev_dev.emit(op, value)


## The profile is fresh already. A higher level is celebrated as after a game.
func _on_dev_answer(op: String, error: String) -> void:
	dev_dialog.release()
	if op == "season_test" and error == "already_paid":
		online_events.ev_toast.emit("Тестовая награда уже получена")
	elif op == "season_test" and error.is_empty():
		dev_dialog.close()
		season_dialog.present({"season":0, "rank":50, "top":50, "chips":200, "king":false}, profile.user_id, true)
	elif not error.is_empty():
		online_events.ev_toast.emit("Dev: сервер отказал · %s" % error)
	elif op == "newcomer":
		online_events.ev_toast.emit("Вы новичок · перезапустите игру")
	elif dev_dialog.visible and profile.level > _dev_level:
		dev_dialog.close()
		reward_show.show_level(profile.level)


func _on_title_failed() -> void:
	if not title_dialog.visible:
		return # «Новые награды» asked and says it itself.
	title_dialog.release()
	online_events.ev_toast.emit("Не удалось сохранить титул")


func _on_avatar_failed(request: RefCounted) -> void:
	if avatar_dialog.release(request):
		online_events.ev_toast.emit("Не удалось сменить персонажа")


func _on_friend_answer(user_id: String, state: String) -> void:
	if friends_window.finish_request(user_id, state):
		_show_requests()
	online_events.ev_toast.emit({"sent": "Заявка отправлена", "friend": "Теперь вы друзья"}.get(state, "Не получилось. Попробуйте ещё раз"))
	online_events.ev_load_social.emit()


func _open_name_dialog(first: bool) -> void:
	name_edit.text = profile.display_name
	name_error.hide()
	if first and _autoplay_quick:
		name_dialog.open_dialog("Как вас зовут?", "Введите имя — и сразу за стол.", "Играть вчетвером")
	elif first:
		name_dialog.open_dialog("Как вас зовут?", "Так вас увидят соперники и друзья за столом. Имя можно поменять в аккаунте.", "Готово")
	else:
		name_dialog.open_dialog("Новое имя", "Так вас увидят соперники и друзья за столом.", "Сохранить")
	name_edit.grab_focus()
	name_edit.select_all()
	_log.info("name_dialog", {"first": first})


func _on_name_confirmed() -> void:
	var player_name := name_edit.text.strip_edges()
	if player_name.is_empty():
		_show_name_error("Введите имя")
		return
	name_dialog.primary_button.disabled = true
	online_events.ev_set_name.emit(player_name)


func _on_name_suggested(player_name: String) -> void:
	name_edit.text = player_name
	name_error.hide()


func _on_name_saved(player_name: String) -> void:
	name_dialog.primary_button.disabled = false
	if not name_dialog.visible:
		return
	var play := _autoplay_quick
	name_dialog.close() # a close cancels the autoplay, so it is read before
	online_events.ev_toast.emit("Теперь вы — %s" % player_name)
	if play:
		_on_play("quick", 4)


func _show_name_error(message: String) -> void:
	name_dialog.primary_button.disabled = false
	name_error.text = message
	name_error.show()


func _on_play(mode: String, seats: int) -> void:
	online_events.ev_mark_visited.emit()
	_log.info("play", {"mode": mode, "seats": seats})
	online_events.ev_find_table.emit(mode, seats, 0)


func _on_fee_chosen(fee: int, seats: int) -> void:
	if profile.balance < fee:
		return
	_pending_fee = fee
	_pending_seats = seats
	var cup := tournaments_window.cup_title(fee)
	var prize_lines := ""
	var shares := profile.paid_shares(seats)
	for i in shares.size():
		prize_lines += "\n%d место — %d %%" % [i + 1, int(shares[i])]
	fee_dialog.open_dialog("%s · %s" % [cup if not cup.is_empty() else "Турнир", Cards.seats_word(seats)],
		"Взнос: %s фишек\nБанк: %s фишек\n\nПризы:%s\n\nОтмена поиска возвращает взнос." % [
			Cards.chips(fee), Cards.chips(fee * seats), prize_lines],
		"Войти за %s" % Cards.chips(fee), "Отмена")


func _on_fee_confirmed() -> void:
	fee_dialog.close()
	_log.info("play_paid", {"fee": _pending_fee, "seats": _pending_seats})
	online_events.ev_find_table.emit("series", _pending_seats, _pending_fee)


func _on_new_company(member_ids: Array) -> void:
	if member_ids.size() > FriendsWindow.MAX_GUESTS:
		online_events.ev_toast.emit("Выберите до %d друзей" % FriendsWindow.MAX_GUESTS)
		return
	_pending_members = member_ids
	company_name_edit.text = ""
	var hint := "Постоянный код для вашей компании"
	if not member_ids.is_empty():
		hint = "Компания появится у всех · %d чел." % (member_ids.size() + 1)
	company_dialog.open_dialog("Новая компания", hint, "Создать комнату", "Отмена")
	company_name_edit.grab_focus()


func _on_company_confirmed() -> void:
	var title := company_name_edit.text.strip_edges()
	if title.is_empty():
		online_events.ev_toast.emit("Введите название")
		return
	company_dialog.close()
	online_events.ev_create_company.emit(title, _pending_members)


## The welcome comes on screen (maybe long after `initialize`, with the signed-in profile): greeting,
## question, and the prompt for a player who waits. Nothing here blocks a tap.
func _play_welcome() -> void:
	if not _welcome.is_visible_in_tree() or _challenge.picked >= 0:
		return
	_fit_backdrop()
	_backdrop.play()
	_title_box.pop()
	_challenge.play_invite(question_delay)
	_prompt_box.pop(prompt_delay)


## The art stands in the slot of the layout, the light behind the cards.
func _fit_backdrop() -> void:
	var slot := _challenge.get_parent() as Control
	_backdrop.place(slot.get_global_rect(), _challenge.cards_rect())


func _offer_lesson() -> void:
	$Welcome/Box/Prompt.hide()
	_offer.show()
	$Welcome/Box/SkipSlot.show()
	_offer.modulate.a = 0.0
	create_tween().tween_property(_offer, "modulate:a", 1.0, offer_fade_sec)
	_invite_box.show()
	_invite_box.pop()


func _decline_lesson() -> void:
	_declined = true
	_welcome.hide()
	home_window.hero.modulate.a = 1.0
	online_events.ev_mark_visited.emit()


func _start_lesson() -> void:
	if _welcome.visible:
		_decline_lesson()
	else:
		online_events.ev_mark_visited.emit()
	_log.info("lesson")
	online_events.ev_start_lesson.emit()


## The row of that game turns from «Идёт» into a result that waits.
func _on_game_finished() -> void:
	if games_window.visible:
		online_events.ev_load_games.emit()


func _on_delete_confirmed() -> void:
	delete_dialog.close()
	online_events.ev_delete_account.emit()


func _on_account_deleted() -> void:
	leaders_window.forget()
	window_stack.open_stacked_window(home_window)
	online_events.ev_toast.emit("Аккаунт удалён · создан новый гостевой профиль")
