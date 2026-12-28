@tool
extends GiftDialog

## A separate dialog and event bus. No claim, including a retry, reaches Online.
@export var fallback: Array[int] = [5, 5, 10, 10, 15, 15, 40]
var _demo_lean := false
var _time := 0.0
var _fail_once := false


func _ready() -> void:
	if not Engine.is_editor_hint():
		gift = ClubGift.new()
		events = OnlineEvents.new()
	super()
	if Engine.is_editor_hint():
		return
	_listener.add(events.ev_claim_club_gift, _simulate)
	_listener.add(events.ev_load_club_gift, _retry)


func preview(mode: String, day: int, live: ClubGift, target: Control) -> void:
	_demo_lean = mode == "gift_tilt"
	if _demo_lean:
		tilt = Tilt.new()
	_fail_once = mode == "gift_retry"
	gift.amounts.assign(live.amounts if live.amounts.size() == 7 else fallback)
	gift.bonus = live.bonus
	gift.slot = day
	gift.amount = gift.amounts[day - 1]
	gift.claimed = mode == "gift_done"
	gift.total = day - 1 + int(gift.claimed)
	gift.set_state(ClubGift.State.CLAIMED if gift.claimed else ClubGift.State.READY)
	open_gift(target)
	title_label.text = "Dev · Подарок %d/7" % day


func _process(delta: float) -> void:
	if _demo_lean:
		_time += delta
		tilt.lean = Vector2(sin(_time * 1.8), sin(_time * 2.5))
	super(delta)


func _retry() -> void:
	if gift.state == ClubGift.State.RETRY:
		gift.set_state(ClubGift.State.READY)


func _simulate(_day: String, _schedule: String, _total: int, token: RefCounted) -> void:
	if gift.state != ClubGift.State.READY:
		return
	gift.set_state(ClubGift.State.CLAIMING)
	await get_tree().create_timer(0.35).timeout
	if not visible:
		return
	if _fail_once:
		_fail_once = false
		gift.set_state(ClubGift.State.RETRY)
		return
	gift.claimed = true
	gift.total += 1
	gift.set_state(ClubGift.State.CLAIMED)
	events.ev_club_gift_result.emit(token, gift.amount)
