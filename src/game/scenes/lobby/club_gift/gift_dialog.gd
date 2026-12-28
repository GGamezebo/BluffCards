@tool
class_name GiftDialog
extends ModalDialog

@export var gift: ClubGift
@export var events: OnlineEvents
@export var hero: TextureRect
@export var rays: TextureRect
@export var price: Label
@export var slots: Array[GiftSlot]
@export var sealed: Texture2D
@export var opened: Texture2D
@export var golden: Texture2D
@export var coin: TextureRect
@export var sfx: SfxPlayer
@export var cue: SfxCue
@export var static_mode := false
var _token: RefCounted
var _target: Control
var _flight: Tween
var _effects: Array[Control] = []


func _ready() -> void:
	super()
	if Engine.is_editor_hint():
		return
	ev_primary.connect(_act)
	ev_closed.connect(_stop)
	gift.changed.connect(_refresh)
	events.ev_club_gift_result.connect(_on_result)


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
	sfx.play(cue)
	if static_mode:
		return
	hero.pivot_offset = hero.size / 2
	_flight = create_tween().set_parallel()
	_flight.finished.connect(_clear_effects)
	_unwrap()
	_flight.tween_property(hero, "scale", Vector2.ONE, 0.45).from(Vector2(0.78, 0.1)).set_delay(0.08).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_flight.tween_property(rays, "modulate:a", 0.55, 0.7).from(1.0)
	if is_instance_valid(_target) and _target.is_visible_in_tree():
		var start := hero.get_global_rect().get_center() - coin.size / 2
		var end := _target.get_global_rect().get_center() - coin.size / 2
		for i in 3:
			var chip := coin.duplicate() as TextureRect
			add_child(chip)
			_effects.append(chip)
			chip.show()
			chip.global_position = start + Vector2((i - 1) * 54, 0)
			var delay := 0.18 + 0.07 * i
			_flight.tween_property(chip, "modulate:a", 1.0, 0.08).from(0.0).set_delay(delay)
			_flight.tween_property(chip, "global_position", end, 0.54).set_delay(delay).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
			_flight.tween_property(chip, "modulate:a", 0.0, 0.1).set_delay(delay + 0.44)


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
	hero.scale = Vector2.ONE
	rays.modulate.a = 0.55
