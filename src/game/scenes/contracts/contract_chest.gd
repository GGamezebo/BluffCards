class_name ContractChest
extends Button

## The chest under the tickets: shut with a padlock, ready (no padlock, a soft light, it stirs now and
## then), open with a stamp. It only shows and plays; who may open it is decided by the server.

signal ev_lid_open

@export_group("Nodes")
@export var shut: TextureRect
@export var full: TextureRect
@export var art: Control
@export var glow: CanvasItem
@export var gems: GemRow
@export var count: Label
@export var lock: TextureRect
@export var stamp: TextureRect
@export var gain: Label
@export_group("Feel")
@export var shake_sec: float = 0.36
@export var shake_degrees: float = 3.5
@export var pop_sec: float = 0.5
@export var gain_rise: float = 74.0
@export var gain_sec: float = 1.5
## A ready chest stirs this often.
@export var stir_every_sec: float = 2.8
@export var glow_ready: float = 0.62

var state: String = ""
var _tween: Tween
var _idle: Tween


func show_state(new_state: String, done: Array[bool], animate: bool = false) -> void:
	var fresh := animate and new_state == "ready" and state == "closed"
	state = new_state
	gems.show_done(done, animate)
	count.text = "%d/%d" % [done.count(true), maxi(3, done.size())]
	if _tween != null:
		_tween.kill()
	_settle(state == "claimed")
	_stir(state == "ready")
	if fresh and is_inside_tree():
		lock.show()
		_tween = create_tween().set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_IN)
		_tween.tween_property(lock, "position:y", lock.position.y + 26.0, 0.34)
		_tween.parallel().tween_property(lock, "modulate:a", 0.0, 0.34)
		_tween.tween_callback(_reset_lock.bind(lock.position.y))


## The confirmed opening; `coins` 0 = it was already open (another device): no number to show.
func play_open(coins: int) -> void:
	state = "claimed"
	_stir(false)
	if _tween != null:
		_tween.kill()
	lock.hide()
	_tween = create_tween().set_trans(Tween.TRANS_SINE)
	var part := shake_sec / 5.0
	for i in 4:
		_tween.tween_property(art, "rotation_degrees", shake_degrees * (1 if i % 2 == 0 else -1), part)
	_tween.tween_property(art, "rotation_degrees", 0.0, part)
	_tween.parallel().tween_property(art, "scale", Vector2(1.08, 0.88), part)
	_tween.tween_callback(func() -> void:
		_settle(true)
		stamp.hide()
		ev_lid_open.emit())
	_tween.tween_property(art, "scale", Vector2.ONE, pop_sec).from(Vector2(0.9, 1.16)).set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)
	_tween.parallel().tween_property(glow, "modulate:a", 0.32, pop_sec * 2.4).from(1.0)
	if coins > 0:
		gain.text = "+%d" % coins
		gain.show()
		var home := gain.position.y
		_tween.parallel().tween_property(gain, "position:y", home - gain_rise, gain_sec).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		_tween.parallel().tween_property(gain, "modulate:a", 0.0, gain_sec * 0.35).from(1.0).set_delay(gain_sec * 0.65)
	_tween.parallel().tween_callback(stamp.show).set_delay(pop_sec)
	_tween.parallel().tween_property(stamp, "scale", Vector2.ONE, 0.32).from(Vector2.ONE * 2.0).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT).set_delay(pop_sec)
	if coins > 0:
		_tween.tween_property(gain, "position:y", gain.position.y, 0.0)
		_tween.tween_callback(gain.hide)


## A shut chest answers a tap.
func refuse() -> void:
	if _tween != null and _tween.is_running():
		return
	_tween = create_tween().set_trans(Tween.TRANS_SINE)
	for angle: float in [2.0, -1.6, 1.0, 0.0]:
		_tween.tween_property(art, "rotation_degrees", angle, 0.055)


func _settle(open: bool) -> void:
	shut.visible = not open
	full.visible = open
	stamp.visible = open
	stamp.scale = Vector2.ONE
	lock.visible = state == "closed"
	gain.hide()
	art.rotation = 0.0
	art.scale = Vector2.ONE
	glow.modulate.a = 0.32 if open else (glow_ready if state == "ready" else 0.0)


func _reset_lock(home: float) -> void:
	lock.hide()
	lock.modulate.a = 1.0
	lock.position.y = home


func _stir(on: bool) -> void:
	if _idle != null:
		_idle.kill()
		_idle = null
	if not on or not is_inside_tree():
		return
	_idle = create_tween().set_loops().set_trans(Tween.TRANS_SINE)
	_idle.tween_interval(stir_every_sec)
	for angle: float in [1.8, -1.8, 1.2, 0.0]:
		_idle.tween_property(art, "rotation_degrees", angle, 0.07)
	_idle.parallel().tween_property(glow, "modulate:a", 1.0, 0.2)
	_idle.tween_property(glow, "modulate:a", glow_ready, 0.7)
