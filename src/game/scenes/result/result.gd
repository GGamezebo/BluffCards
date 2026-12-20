extends IScene

## «Итог стола» (concept/design «final»): winners, places, chips, «уважение» to the opponents,
## «Ещё раз» (same format again / back to the friends room) and «На главную».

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
@export var coins_line: ListLine
@export var respect_title: Label
@export var respect_box: Container
@export var again_button: Button
@export var home_button: Button
@export var avatar_scene: PackedScene
@export var line_scene: PackedScene
@export var respect_scene: PackedScene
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


func initialize(data: Dictionary) -> void:
	_log = LogChannel.new("result", log_settings)
	if data.get("demo", false):
		table_view.set_view(demo_view.data.duplicate(true))
	_listener.add(match_events.ev_view, func(_v: Dictionary, _e: Array) -> void: _render())
	_listener.add(again_button.pressed, _on_again)
	_listener.add(home_button.pressed, func() -> void: match_events.ev_leave.emit(""))
	_listener.add(profile.changed, func() -> void: app_bar.set_balance(profile.balance))
	app_bar.set_balance(profile.balance)
	_listener.add(app_bar.ev_home, func() -> void: match_events.ev_leave.emit(""))
	# No inactive account affordance after a match: return to the lobby first.
	app_bar.account_button.hide()
	_render()
	var res := table_view.result()
	var place := int(res.get("place", 0))
	_arrive(place)
	_play_outcome(place, int(res.get("coins", 0)) if table_view.kind() == "public" else 0)
	_log.info("open", {"place": res.get("place", 0), "coins": res.get("coins", 0), "kind": table_view.kind()})


## Only the first view stages the arrival. Presence updates can rebuild the rows underneath it.
func _arrive(place: int) -> void:
	var won := place == 1
	_arrival = create_tween().set_parallel().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	frame.modulate.a = 0.18
	_arrival.tween_property(frame, "modulate:a", 1.0, 0.26)
	for item: Control in [winner_faces, winner_names, winner_sub, places_box, coins_line, respect_title, respect_box]:
		var delay := 0.08
		if item == places_box:
			delay = 0.26 if won else 0.14
		elif item == coins_line or item == respect_title or item == respect_box:
			delay = 0.34 if won else 0.18
		elif item != winner_faces:
			delay = 0.16 if won else 0.1
		item.modulate.a = 0.28 if item == respect_box else 0.0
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


func deinit() -> void:
	if _arrival != null:
		_arrival.kill()
	if _payout != null:
		_payout.kill()
	_listener.deinit()
	super.deinit()


func _default_data() -> Dictionary:
	return {"demo": true}


func _render() -> void:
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
			avatar.custom_minimum_size = Vector2.ONE * (86.0 if placements[0].size() > 5 else 100.0)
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
	var start := 1
	for group in placements:
		var line := line_scene.instantiate() as ListLine
		places_box.add_child(line)
		var who: PackedStringArray = []
		for seat in group:
			who.append(_name_of(int(seat)))
		line.setup("%d место" % start, ", ".join(who))
		line.caption_label.size_flags_horizontal = Control.SIZE_FILL
		line.caption_label.text_overrun_behavior = TextServer.OVERRUN_NO_TRIMMING
		line.value_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		line.value_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		if group.has(view.own_seat()) or group.has(float(view.own_seat())):
			line.caption_label.add_theme_color_override("font_color", Color(0.973, 0.91, 0.69, 1))
			line.value_label.add_theme_color_override("font_color", Color(0.973, 0.91, 0.69, 1))
		start += (group as Array).size()
	coins_line.setup("Фишки", "+%s" % Cards.chips(int(res.get("coins", 0))) if view.kind() == "public" else "без фишек · стол друзей")
	for child in respect_box.get_children():
		respect_box.remove_child(child)
		child.queue_free()
	for i in view.seats().size():
		if i == view.own_seat():
			continue
		var button := respect_scene.instantiate() as Button
		respect_box.add_child(button)
		button.text = view.seat_name(i)
		button.disabled = _respected.has(i)
		button.pressed.connect(_on_respect.bind(i, button))
	again_button.text = "В комнату" if view.kind() == "friends" else "Ещё раз"


## The result is about my seat even when a bot has finished the game for me.
func _name_of(seat: int) -> String:
	return "Вы" if seat == table_view.own_seat() else table_view.seat_name(seat)


func _on_respect(seat: int, button: Button) -> void:
	_respected.append(seat)
	button.disabled = true
	button.text = "✓ " + table_view.seat_name(seat)
	match_events.ev_intent.emit(MatchOps.RESPECT, {"seat": seat})


func _on_again() -> void:
	var view := table_view
	_log.info("again", {"kind": view.kind(), "mode": view.mode(), "size": view.size(), "fee": view.fee()})
	if view.kind() == "friends":
		match_events.ev_intent.emit(MatchOps.AGAIN, {})
	elif view.fee() > 0:
		match_events.ev_leave.emit("tournaments")
	else:
		online_events.ev_find_table.emit(view.mode(), view.size(), 0)
