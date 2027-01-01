class_name ResultRow
extends PanelContainer

## One player of the result in one line. If they earned bonuses, a small round mark says that the row
## opens: a tap anywhere on it slides the signs out below, the next one takes them back. The cells are
## filled by the result screen.

## The player opened or closed the row.
signal ev_toggled(open: bool)
## The row has grown a step: the screen may keep it in sight.
signal ev_grown

@export_group("Nodes")
@export var toggle: Button
@export var mark: Control
@export var mark_icon: TextureRect
@export var drawer: Control
@export var awards: AwardStrip
@export_group("Feel")
@export var open_sec: float = 0.34
@export var close_sec: float = 0.26
## The signs start this share of their height above their place and slide down with the edge.
@export_range(0.0, 1.0) var slide: float = 0.6
@export var glint_scale: float = 1.3
@export var glint_sec: float = 0.8

var is_open: bool = false
var _share: float = 0.0
var _tween: Tween


func _ready() -> void:
	toggle.pressed.connect(_on_pressed)
	drawer.resized.connect(_lay_out)
	awards.minimum_size_changed.connect(_lay_out)
	_lay_out()


## After the awards are filled. A row without them stays a plain line.
func setup(open: bool, player_name: String) -> void:
	var any := not awards.is_empty()
	mark.visible = any
	toggle.disabled = not any
	toggle.mouse_filter = Control.MOUSE_FILTER_PASS if any else Control.MOUSE_FILTER_IGNORE
	toggle.focus_mode = Control.FOCUS_ALL if any else Control.FOCUS_NONE
	toggle.accessibility_name = tr("Бонусы · %s") % tr(player_name)
	is_open = open and any
	_share = 1.0 if is_open else 0.0
	_lay_out()


## One soft flash of a sign; while the row is shut, of its mark.
func glint(id: String) -> void:
	if is_open:
		awards.glint(id)
		return
	mark_icon.pivot_offset = mark_icon.size * 0.5
	var tween := mark_icon.create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	tween.tween_property(mark_icon, "scale", Vector2.ONE * glint_scale, glint_sec * 0.35)
	tween.parallel().tween_property(mark_icon, "modulate", Color(1.5, 1.4, 1.2), glint_sec * 0.35)
	tween.tween_property(mark_icon, "scale", Vector2.ONE, glint_sec * 0.65)
	tween.parallel().tween_property(mark_icon, "modulate", Color.WHITE, glint_sec * 0.65)


func _on_pressed() -> void:
	is_open = not is_open
	ev_toggled.emit(is_open)
	if _tween != null:
		_tween.kill()
	_tween = create_tween().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT if is_open else Tween.EASE_IN_OUT)
	_tween.tween_method(_move, _share, 1.0 if is_open else 0.0, open_sec if is_open else close_sec)


func _move(share: float) -> void:
	_share = share
	_lay_out()
	if is_open:
		ev_grown.emit()


func _lay_out() -> void:
	awards.visible = _share > 0.0 and not awards.is_empty()
	drawer.visible = awards.visible
	mark_icon.pivot_offset = mark_icon.size * 0.5
	mark_icon.rotation = PI * _share
	if not awards.visible:
		drawer.custom_minimum_size.y = 0.0
		return
	var full := awards.get_combined_minimum_size().y
	awards.size = Vector2(drawer.size.x, full)
	awards.position.y = -full * slide * (1.0 - _share)
	awards.modulate.a = _share
	drawer.custom_minimum_size.y = roundf(full * _share)
