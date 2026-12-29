class_name RematchBar
extends HBoxContainer

## «Реванш» in the first row of the result's dock: the golden call (with the first face and the seconds once
## somebody has called), or, after the own yes, the faces of those who agreed, the seconds and «Отмена».
## Shows only what the server says (`rematch` of the view, server/ts/src/rematch.ts) and never changes the
## height of its row. It asks nobody: the result screen sends the votes.

signal ev_vote(on: bool)
## Somebody called while the player had not: once per game.
signal ev_called
## No answer came in time: the buttons are free again.
signal ev_unlocked

enum Mode {NONE, OFFER, CALL, WAIT, STARTED}

## A tap waits for the server's answer at most this long.
@export var answer_sec: float = 2.0
## The end of the gathering may come this much later than the own clock says; then the bar gives up.
@export var grace_sec: float = 3.0
## The gold ring of a new face goes out in this time.
@export var glint_sec: float = 0.45
@export_group("Nodes")
@export var call_button: Button
@export var call_face: Avatar
@export var call_seconds: Label
## Drawn over the call button: dimmed while a tap waits for its answer.
@export var call_row: Control
@export var wait_panel: Control
## Seats of the row for faces, first the own one.
@export var faces: Array[Avatar] = []
@export var more: Label
@export var wait_seconds: Label
@export var cancel_button: Button

var mode: Mode = Mode.NONE
## The own vote sent and not answered yet: 1 = yes, -1 = cancel, 0 = nothing on the way.
var asked: int = 0
var request_id := 0
var _uncertain := false
var _ends_ms: int = 0
var _asked_ms: int = 0
var _known: Array = []
var _called: bool = false
var _glints: Dictionary[Avatar, Tween] = {}


func _ready() -> void:
	call_button.pressed.connect(_ask.bind(true))
	cancel_button.pressed.connect(_ask.bind(false))
	_draw_state()


## `data` = what the server says; `people` = {seat: {"avatar", "name"}}, `own` = the own seat.
func show_state(data: Dictionary, people: Dictionary, own: int) -> void:
	var state := str(data.get("state", ""))
	var voted := bool(data.get("voted", false))
	var votes: Array = data.get("seats", []).map(func(s: Variant) -> int: return int(s))
	# Another player's vote may arrive before the answer to the own one.
	if state in ["closed", "started"] or (not voted and int(data.get("ack", -1)) == request_id):
		_uncertain = false
		asked = 0
	elif asked > 0 and voted:
		asked = 0
	match state:
		"offer": mode = Mode.OFFER
		"open": mode = Mode.WAIT if voted else Mode.CALL
		"started": mode = Mode.STARTED if voted else Mode.NONE
		_: mode = Mode.NONE
	if state == "open":
		_ends_ms = Time.get_ticks_msec() + int(float(data.get("left", 0.0)) * 1000.0)
	if own in votes:
		votes.erase(own)
		votes.push_front(own)
	if mode == Mode.CALL and not votes.is_empty():
		_put(call_face, people.get(votes[0], {}))
		if not _called:
			_called = true
			_glint(call_face)
			ev_called.emit()
	elif mode in [Mode.WAIT, Mode.STARTED]:
		for i in faces.size():
			faces[i].visible = i < votes.size()
			if faces[i].visible:
				_put(faces[i], people.get(votes[i], {}))
				if not votes[i] in _known:
					_glint(faces[i])
		more.visible = votes.size() > faces.size()
		more.text = "+%d" % (votes.size() - faces.size())
	_known = votes if mode in [Mode.WAIT, Mode.STARTED] else []
	_draw_state()


## The offer is gone (no connection, refused).
func clear() -> void:
	asked = 0
	show_state({}, {}, -1)


## The own yes is given or on its way: leaving has to take it back first.
func is_engaged() -> bool:
	return _uncertain or mode == Mode.WAIT or asked != 0


## Sends the cancel for a way out, whatever is on the way already.
func withdraw() -> void:
	asked = 0
	_ask(false)


func seconds_left() -> int:
	return maxi(0, ceili((_ends_ms - Time.get_ticks_msec()) / 1000.0))


func _ask(on: bool) -> void:
	if asked != 0 or mode == Mode.STARTED or (mode == Mode.NONE and on):
		return
	request_id += 1
	_uncertain = true
	asked = 1 if on else -1
	_asked_ms = Time.get_ticks_msec()
	_draw_state()
	ev_vote.emit(on)


func _process(_delta: float) -> void:
	var now := Time.get_ticks_msec()
	if asked != 0 and now - _asked_ms > answer_sec * 1000.0:
		asked = 0
		_draw_state()
		ev_unlocked.emit()
	if mode in [Mode.CALL, Mode.WAIT]:
		if now - _ends_ms > grace_sec * 1000.0:
			clear()
			ev_unlocked.emit()
			return
		_draw_seconds()


func _draw_state() -> void:
	visible = mode != Mode.NONE
	set_process(asked != 0 or mode in [Mode.CALL, Mode.WAIT])
	var waiting := mode in [Mode.WAIT, Mode.STARTED]
	call_button.visible = not waiting
	call_face.visible = mode == Mode.CALL
	call_seconds.visible = mode == Mode.CALL
	call_row.modulate.a = 0.55 if asked != 0 else 1.0
	wait_panel.visible = waiting
	cancel_button.visible = waiting
	cancel_button.disabled = asked != 0 or mode == Mode.STARTED
	_draw_seconds()


func _draw_seconds() -> void:
	var text := tr("%d с") % seconds_left()
	call_seconds.text = text
	wait_seconds.text = tr("Садимся…") if mode == Mode.STARTED else text


func _put(face: Avatar, who: Dictionary) -> void:
	var id := int(who.get("avatar", 0))
	if face.avatar_id != id or face.display_name != str(who.get("name", "")):
		face.setup(id, str(who.get("name", "")))


## A gold ring that goes out; without it the face and its tick say the same.
func _glint(face: Avatar) -> void:
	if not is_inside_tree():
		return
	if _glints.has(face):
		_glints[face].kill()
	face.ring = true
	face.ring_panel.modulate.a = 1.0
	var tween := create_tween()
	_glints[face] = tween
	tween.tween_property(face.ring_panel, "modulate:a", 0.0, glint_sec).set_trans(Tween.TRANS_SINE)
	tween.tween_callback(func() -> void:
		face.ring = false
		face.ring_panel.modulate.a = 1.0)
