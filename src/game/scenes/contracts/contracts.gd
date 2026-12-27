extends IScene

## «Контракты дня»: three goals of the server day, the chest and one button. Opens over the screen that
## asked for it, which stays underneath as it was: App/Lobby/Contracts or App/Result/ResultContracts.
## Payload {"from": "lobby" | "result"}. Closes with `ev.close_contracts` {"play": the main button was pressed}:
## what «Играть» / «Ещё раз» does is the business of the screen below. The chest is paid by the server only.

@export var contracts: DailyContracts
@export var online_events: OnlineEvents
@export var profile: PlayerProfile
@export var log_settings: LogSettings
## Shown when the scene runs alone (F6).
@export var demo_contracts: DailyContracts
## What this device has already shown (`ContractMarks`).
@export var marks_path: String = "user://contracts.cfg"
@export_group("Nodes")
@export var app_bar: AppBar
@export var close_button: Button
@export var letter: ContractLetter
@export var clock: Label
@export var clock_line: Control
@export var tickets: Array[ContractTicket] = []
@export var chest: ContractChest
## Goals and chest; empty while nothing is known.
@export var board: CanvasItem
@export var message: Label
@export var main_button: Button
@export var hint: ResultHint
@export var hint_timer: Timer
## Chips that fly from the chest to the wallet.
@export var flying: Array[Control] = []
@export_group("Feel")
@export var arrive_sec: float = 0.2
@export var arrive_step_sec: float = 0.05
@export var chip_sec: float = 0.62
@export var chip_step_sec: float = 0.055
@export var chip_arc: float = 150.0
## The main button wakes up this long after the chest has opened: no tap goes through into a search.
@export var rest_sec: float = 0.9
@export_group("Sound")
@export var sfx: SfxPlayer
@export var seal_cue: SfxCue
@export var stamp_cue: SfxCue
@export var locked_cue: SfxCue
@export var chest_cue: SfxCue
@export var chips_cue: SfxCue

var _listener := EventListener.new()
var _log: LogChannel
var _from: String = "lobby"
var _shown_day: String = ""
## A claim is on its way: the board waits for its end.
var _busy: bool = false
## The chest is opening on screen.
var _opening: bool = false
var _closing: bool = false
var _balance: int = 0
var _second: int = -1
var _arrival: Tween
var _flight: Tween


func initialize(data: Dictionary) -> void:
	_log = LogChannel.new("contracts", log_settings)
	_from = str(data.get("from", "lobby"))
	if data.get("demo", false):
		contracts = demo_contracts
	_listener.add(contracts.changed, _render)
	_listener.add(profile.changed, _show_profile)
	_listener.add(online_events.ev_contracts_claimed, _on_claimed)
	_listener.add(online_events.ev_contracts_failed, _on_failed)
	_listener.add(close_button.pressed, _close.bind(false))
	_listener.add(app_bar.ev_home, _close.bind(false))
	_listener.add(main_button.pressed, _on_main)
	_listener.add(chest.pressed, _on_chest)
	_listener.add(chest.ev_lid_open, _on_lid_open)
	_listener.add(letter.ev_seal_broken, sfx.play.bind(seal_cue))
	_listener.add(hint_timer.timeout, hint.hide)
	for ticket in tickets:
		_listener.add(ticket.ev_explain, _explain)
		_listener.add(ticket.ev_stamped, sfx.play.bind(stamp_cue))
	# The window belongs to one moment of the day: no way to the account from here.
	app_bar.account_button.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for chip in flying:
		chip.hide()
	_show_profile()
	_render()
	_arrive()
	online_events.ev_load_contracts.emit()
	_log.info("open", {"from": _from, "day": contracts.day, "chest": contracts.chest})


func deinit() -> void:
	for tween: Tween in [_arrival, _flight]:
		if tween != null:
			tween.kill()
	_listener.deinit()
	super.deinit()


func _default_data() -> Dictionary:
	return {"demo": true}


func _process(_delta: float) -> void:
	var left := contracts.seconds_left()
	if left != _second:
		_second = left
		clock.text = DailyContracts.clock(left)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		_close(false)


func _render() -> void:
	if _busy or _opening:
		return
	var known := contracts.is_ready()
	board.visible = known
	clock_line.modulate.a = 1.0 if known else 0.0
	message.visible = not known
	message.text = "Контракты скоро вернутся" if contracts.state == DailyContracts.State.OFF else "Ждём сервер…"
	if known:
		var same := _shown_day == contracts.day
		for i in tickets.size():
			tickets[i].visible = i < contracts.goals.size()
			if tickets[i].visible:
				tickets[i].show_goal(contracts.goals[i], same)
		chest.show_state(contracts.chest, contracts.done(), same)
		if not same:
			_open_day()
	elif _shown_day.is_empty():
		letter.show_whole()
	_show_button()


## The seal of a new day breaks once, then the letter lies open.
func _open_day() -> void:
	_shown_day = contracts.day
	if ContractMarks.new(marks_path).first_time(ContractMarks.OPENED, profile.user_id, contracts.day):
		letter.break_seal()
	else:
		letter.show_broken()


func _show_button() -> void:
	main_button.text = "Открыть сундук" if contracts.can_open_chest() else ("Ещё раз" if _from == "result" else "Играть")
	main_button.disabled = _busy or _opening or _closing


func _show_profile() -> void:
	app_bar.set_prestige(profile.prestige)
	app_bar.set_portrait(profile.avatar)
	# The chest's chips reach the wallet when they are seen to.
	if not _busy and not _opening:
		_balance = profile.balance
		app_bar.set_balance(_balance)


func _arrive() -> void:
	_arrival = create_tween().set_parallel().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	var items: Array[Control] = []
	items.assign(tickets)
	items.append(chest)
	for i in items.size():
		items[i].modulate.a = 0.0
		_arrival.tween_property(items[i], "modulate:a", 1.0, arrive_sec).set_delay(i * arrive_step_sec)


func _on_main() -> void:
	if contracts.can_open_chest():
		_claim()
	else:
		_close(true)


func _on_chest() -> void:
	if _busy or _opening:
		return
	if contracts.can_open_chest():
		_claim()
	elif contracts.chest == "closed":
		chest.refuse()
		sfx.play(locked_cue)
		_explain(chest.gems, "Три контракта · +%d" % contracts.chest_coins)


## The same for the chest and the main button.
func _claim() -> void:
	if _busy or _opening or _closing:
		return
	_busy = true
	hint.hide()
	_show_button()
	_log.info("claim", {"day": contracts.day})
	online_events.ev_claim_contracts.emit(contracts.day)


func _on_claimed(coins: int) -> void:
	if not _busy:
		return
	_busy = false
	_opening = true
	_show_button()
	chest.play_open(coins)
	sfx.play(chest_cue)
	_log.info("chest_open", {"coins": coins})


func _on_failed() -> void:
	if not _busy:
		return
	_busy = false
	_show_profile()
	_render()


func _on_lid_open() -> void:
	var target := app_bar.balance_label.get_global_rect().get_center()
	var start := chest.art.get_global_rect().get_center()
	var grown := profile.balance > _balance
	if _flight != null:
		_flight.kill()
	_flight = create_tween().set_parallel()
	if grown:
		for i in flying.size():
			var side := (i - (flying.size() - 1) * 0.5) * 34.0
			_flight.tween_method(_fly.bind(flying[i], start, start.lerp(target, 0.35) + Vector2(side * 3.0, -chip_arc), target), 0.0, 1.0, chip_sec).set_delay(0.12 + i * chip_step_sec).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
		_flight.tween_callback(sfx.play.bind(chips_cue)).set_delay(0.12 + chip_sec * 0.85)
		_flight.tween_method(func(value: float) -> void: app_bar.set_balance(roundi(value)), float(_balance), float(profile.balance), 0.4).set_delay(0.12 + chip_sec)
	_flight.tween_callback(_on_opened).set_delay(maxf(rest_sec, 0.6 + chip_sec if grown else 0.0))


func _fly(t: float, chip: Control, from: Vector2, over: Vector2, to: Vector2) -> void:
	chip.visible = t > 0.0 and t < 1.0
	chip.global_position = from.lerp(over, t).lerp(over.lerp(to, t), t) - chip.size * 0.5
	chip.scale = Vector2.ONE * lerpf(1.15, 0.7, t)
	chip.rotation = t * 5.0


func _on_opened() -> void:
	_opening = false
	_show_profile()
	if _shown_day != contracts.day:
		_render()
	_show_button()


func _explain(anchor: Control, text: String) -> void:
	hint.text = text
	hint.present(anchor)
	hint_timer.start()


func _close(play: bool) -> void:
	if _closing:
		return
	_closing = true
	main_button.disabled = true
	_log.info("close", {"play": play})
	add_event("ev.close_contracts", {"play": play})
