class_name ClubGift
extends Resource

## Only the server moves the cursor. Keep the last good view during a retry.
enum State { HIDDEN, LOADING, READY, CLAIMING, RECONCILING, CLAIMED, RETRY }

var state := State.HIDDEN
var day := ""
var schedule_id := ""
var total := 0
var slot := 0
var amount := 0
var bonus := 0
var amounts: Array[int] = []
var claimed := false
var due_msec := 0
## The server has no gift (an older one, or switched off): nothing to keep a place for.
var off := false


## `switched_off`: the server said so; otherwise its answer is still to come.
func clear(switched_off := false) -> void:
	off = switched_off
	day = ""
	schedule_id = ""
	total = 0
	slot = 0
	amount = 0
	bonus = 0
	claimed = false
	amounts.clear()
	due_msec = 0
	set_state(State.HIDDEN)


func set_state(value: State) -> void:
	state = value
	emit_changed()


func available() -> bool:
	return slot > 0 and state != State.HIDDEN


func apply_snapshot(data: Dictionary) -> bool:
	if not _whole(data.get("bonus", 0)) or data.get("bonus", 0) > 50:
		return false
	if not data.get("day") is String or not data.get("scheduleId") is String or data.scheduleId.is_empty():
		return false
	if not data.get("claimed") is bool or not data.get("rewards") is Array or data.rewards.size() != 7:
		return false
	for field in ["slot", "total", "amount", "serverNowMs", "nextUtcMs", "balance"]:
		if not _whole(data.get(field)):
			return false
	var now := int(data.serverNowMs)
	var tomorrow := int(data.nextUtcMs)
	if Time.get_date_string_from_unix_time(now / 1000) != data.day or tomorrow != (now / 86400000 + 1) * 86400000:
		return false
	var count := int(data.total)
	if count < total or data.day < day or count < int(data.claimed):
		return false
	if data.day == day and claimed and not data.claimed:
		return false
	var index := (count - int(data.claimed)) % 7
	if data.slot != index + 1 or data.amount <= 0:
		return false
	var prices: Array[int] = []
	for item in data.rewards:
		if not item is Dictionary or item.get("kind") != "chips" or not _whole(item.get("amount")) or item.amount < 1:
			return false
		prices.append(int(item.amount))
	if not data.claimed and data.amount != prices[index]:
		return false
	off = false
	day = data.day
	schedule_id = data.scheduleId
	total = count
	claimed = data.claimed
	slot = index + 1
	amount = int(data.amount)
	bonus = int(data.get("bonus", 0))
	prices[index] = amount
	amounts = prices
	due_msec = Time.get_ticks_msec() + tomorrow - now
	set_state(State.CLAIMED if claimed else State.READY)
	return true


func _whole(value: Variant) -> bool:
	return (value is int or value is float) and value >= 0 and value == int(value)
