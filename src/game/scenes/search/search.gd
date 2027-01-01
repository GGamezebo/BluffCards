extends IScene

## «Поиск соперников» (concept/design/noir-club «search», style-studies/noir-club/search-opponents.webp):
## a fan of portrait cards under a loupe, the table format, the wait bar and rotating tips. A full table
## starts at once; after `search_total` s the server gives the free seats to bots. Cancel = leave the
## table (a paid fee comes back).

@export var table_view: TableView
@export var match_events: MatchEvents
@export var profile: PlayerProfile
@export var log_settings: LogSettings
## Shown when the scene runs alone (F6).
@export var demo_view: TableView
@export var app_bar: AppBar
@export var fan: SuspectFan
@export var mode_label: Label
## Paid tables: «Взнос <chip> N» row.
@export var fee_row: Control
@export var fee_label: Label
@export var timer_label: Label
@export var progress: ProgressBar
@export var tip_label: Label
@export var cancel_button: Button
@export_group("Sound")
@export var sfx: SfxPlayer
## A card of the opening fan.
@export var dealt_cue: SfxCue
## An opponent has been found: their card turns over.
@export var found_cue: SfxCue
@export_group("Tips")
## Rotating tips under the table, seconds per tip.
@export var tip_sec: float = 4.0
@export var tips: PackedStringArray = [
	"Проверить можно ровно одну карту из последней пачки.",
	"Коснись карты соперника, чтобы проверить её.",
	"Четыре одинаковые карты в руке сразу уходят в минус.",
	"Положил последние карты — следующий обязан проверить.",
	"Ошибся с проверкой — забираешь всю стопку.",
]

var _listener := EventListener.new()
var _log: LogChannel
var _left: float = 0.0
var _total: float = 20.0
var _tip_time: float = 0.0
var _tip_index: int = 0
var _tip_fade: Tween


func initialize(data: Dictionary) -> void:
	_log = LogChannel.new("search", log_settings)
	if data.get("demo", false):
		table_view.set_view(demo_view.data.duplicate(true))
	_listener.add(match_events.ev_view, func(_v: Dictionary, _e: Array) -> void: _render())
	_listener.add(cancel_button.pressed, _on_cancel)
	_listener.add(app_bar.ev_home, _on_cancel)
	_listener.add(fan.ev_card_dealt, func(i: int) -> void: sfx.play(dealt_cue, i))
	_listener.add(fan.ev_player_found, sfx.play.bind(found_cue))
	app_bar.account_button.hide()
	_listener.add(profile.changed, func() -> void: app_bar.set_balance(profile.balance))
	app_bar.set_balance(profile.balance)
	_render()
	_log.info("open", {"mode": table_view.mode(), "fee": table_view.fee()})


func deinit() -> void:
	_listener.deinit()
	super.deinit()


func _default_data() -> Dictionary:
	return {"demo": true}


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		_on_cancel()
		get_viewport().set_input_as_handled()


func _process(delta: float) -> void:
	_left = maxf(0.0, _left - delta)
	progress.value = (1.0 - _left / maxf(_total, 0.01)) * 100.0
	timer_label.text = tr("Ожидание: %d с") % int(_total - _left)
	_tip_time += delta
	if _tip_time >= tip_sec and not tips.is_empty():
		_tip_time = 0.0
		_tip_index = (_tip_index + 1) % tips.size()
		tip_label.text = tips[_tip_index]
		if _tip_fade != null:
			_tip_fade.kill()
		tip_label.modulate.a = 0.0
		_tip_fade = create_tween()
		_tip_fade.tween_property(tip_label, "modulate:a", 1.0, 0.3)


func _render() -> void:
	var view := table_view
	var title := tr("Одна партия") if view.mode() == "quick" and view.fee() == 0 else view.title()
	mode_label.text = "%s · %s" % [title, Cards.players_word(view.size())] if view.size() > 0 else title
	fee_row.visible = view.fee() > 0
	fee_label.text = Cards.chips(view.fee())
	_total = float(view.data.get("search_total", 20))
	_left = float(view.data.get("search_left", _total))
	var faces: Array = []
	for seat in view.seats():
		if int(seat.get("seat", -1)) != view.me():
			faces.append(int(seat.get("avatar", 0)))
	fan.set_players(faces)
	if not tips.is_empty():
		tip_label.text = tips[_tip_index]


func _on_cancel() -> void:
	_log.info("cancel", {"fee": table_view.fee()})
	match_events.ev_leave.emit("tournaments" if table_view.fee() > 0 else "")
