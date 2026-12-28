@tool
class_name GiftDialog
extends ModalDialog

const ChipFlight = preload("res://src/ui/components/chip_flight/chip_flight.gd")

@export var gift: ClubGift
@export var events: OnlineEvents
@export var hero: TextureRect
@export var rays: TextureRect
@export var price: Label
@export var bonus_label: Label
@export var slots: Array[GiftSlot]
@export var sealed: Texture2D
@export var opened: Texture2D
@export var golden: Texture2D
@export var coin: TextureRect
@export var sfx: SfxPlayer
@export var cue: SfxCue
@export var tilt: Tilt
@export var travel := Vector2(16, 9)
@export var seal_cue: SfxCue
@export var chips_cue: SfxCue
@export var static_mode := false:
	set(value):
		static_mode = value
		if is_node_ready() and not Engine.is_editor_hint():
			_watch()
var _listener := EventListener.new()
var _token: RefCounted
var _target: Control
var _flight: Tween
var _effects: Array[Control] = []


func _ready() -> void:
	super()
	if Engine.is_editor_hint():
		return
	hero.offset_transform_enabled = true
	rays.offset_transform_enabled = true
	_listener.add(ev_primary, _act)
	_listener.add(ev_closed, _stop)
	_listener.add(gift.changed, _refresh)
	_listener.add(events.ev_club_gift_result, _on_result)
	_listener.add(visibility_changed, _watch)
	_watch()


func _watch() -> void:
	var active := is_visible_in_tree() and not static_mode
	tilt.watch(self, active)
	set_process(active)
	if not active:
		hero.offset_transform_position = Vector2.ZERO
		rays.offset_transform_position = Vector2.ZERO


func _process(_delta: float) -> void:
	if Engine.is_editor_hint():
		return
	hero.offset_transform_position = tilt.lean * travel
	rays.offset_transform_position = -tilt.lean * travel * 1.5


func _exit_tree() -> void:
	if not Engine.is_editor_hint():
		tilt.watch(self, false)
		_listener.deinit()


func open_gift(target: Control) -> void:
	if not gift.available():
		return
	_target = target
	open_dialog("Подарок клуба", "", "Забрать")
	_refresh()
	events.ev_load_club_gift.emit()


func _refresh() -> void:
	if not visible:
		return
	if not gift.available():
		close()
		return
	hero.texture = opened if gift.claimed else golden if gift.slot == 7 else sealed
	price.text = "+%d" % gift.amount
	bonus_label.visible = gift.bonus > 0
	bonus_label.text = "↑%d%%" % gift.bonus
	for i in slots.size():
		slots[i].setup(i + 1, gift)
	primary_button.disabled = false
	primary_button.theme_type_variation = &"NoirLevelUpButton"
	match gift.state:
		ClubGift.State.CLAIMED:
			primary_button.text = tr("Готово")
			primary_button.theme_type_variation = &"NoirLineButton"
		ClubGift.State.READY:
			primary_button.text = tr("Забрать")
		ClubGift.State.RETRY:
			primary_button.text = tr("Повторить")
		_:
			primary_button.disabled = true
			primary_button.text = "…"


func _act() -> void:
	match gift.state:
		ClubGift.State.READY:
			_token = RefCounted.new()
			events.ev_claim_club_gift.emit(gift.day, gift.schedule_id, gift.total, _token)
		ClubGift.State.RETRY:
			events.ev_load_club_gift.emit()
		ClubGift.State.CLAIMED:
			close()


func _on_result(token: RefCounted, credited: int) -> void:
	if not visible or token == null or token != _token:
		return
	_token = null
	if credited <= 0:
		return
	if static_mode:
		sfx.play(cue)
		return
	sfx.play(seal_cue)
	hero.pivot_offset = hero.size / 2
	_flight = create_tween().set_parallel()
	_flight.finished.connect(_clear_effects)
	_flight.tween_callback(sfx.play.bind(cue)).set_delay(0.16)
	_unwrap()
	_flight.tween_property(hero, "scale", Vector2.ONE, 0.45).from(Vector2(0.78, 0.1)).set_delay(0.08).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_flight.tween_property(price, "self_modulate", Color(1.35, 1.16, 0.68), 0.14).set_delay(0.16)
	_flight.tween_property(price, "self_modulate", Color.WHITE, 0.32).set_delay(0.30)
	_flight.tween_property(rays, "modulate:a", 0.55, 0.7).from(1.0)
	if is_instance_valid(_target) and _target.is_visible_in_tree():
		var start := hero.get_global_rect().get_center()
		var end := _target.get_global_rect().get_center()
		var count := 5 if gift.slot == 7 else 3
		for i in count:
			var chip := coin.duplicate() as TextureRect
			add_child(chip)
			_effects.append(chip)
			var side := (i - (count - 1) * 0.5) * 85.0
			ChipFlight.add(_flight, chip, start, end, Vector2(side, -92), 0.18 + 0.05 * i, 0.52)
		_flight.tween_callback(sfx.play.bind(chips_cue)).set_delay(0.18 + 0.52 * ChipFlight.CONTACT)


## Two clipped halves of the seal part above the opening envelope.
func _unwrap() -> void:
	for side in [-1, 1]:
		var half := Control.new()
		half.mouse_filter = Control.MOUSE_FILTER_IGNORE
		half.clip_contents = true
		hero.get_parent().add_child(half)
		_effects.append(half)
		half.size = Vector2(hero.size.x / 2, hero.size.y)
		half.position.x = half.size.x if side == 1 else 0.0
		half.offset_transform_enabled = true
		half.offset_transform_position = hero.offset_transform_position
		var wrap := TextureRect.new()
		wrap.mouse_filter = Control.MOUSE_FILTER_IGNORE
		wrap.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		wrap.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		wrap.texture = golden if gift.slot == 7 else sealed
		half.add_child(wrap)
		wrap.size = hero.size
		wrap.position.x = -half.position.x
		_flight.tween_property(half, "position:x", half.position.x + side * 65, 0.3).set_trans(Tween.TRANS_SINE)
		_flight.tween_property(half, "modulate:a", 0.0, 0.2).set_delay(0.08)


func _clear_effects() -> void:
	for effect in _effects:
		effect.queue_free()
	_effects.clear()


func _stop() -> void:
	_token = null
	if _flight != null:
		_flight.kill()
	_clear_effects()
	price.self_modulate = Color.WHITE
	hero.scale = Vector2.ONE
	rays.modulate.a = 0.55
