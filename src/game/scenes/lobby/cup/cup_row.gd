class_name CupRow
extends Button

## One paid trophy as a touchable row: the cup in a soft spotlight on the left (metal by tier,
## `cup_metal.gdshader`), the name and the bank, on the right the entry fee over the gold «Войти»
## plate. The whole row is the button: the plate only shows it and takes no touches of its own. A fee
## the player cannot pay yet stays beautiful but disabled and says how many chips are missing; the
## next one also shows a slim progress bar. The window passes plain values; the row only draws.

## RGB brightness of a row that cannot be entered (alpha is never dimmed).
@export_range(0.2, 1.0) var locked_dim: float = 0.85
## Seconds a glint takes to cross the cup.
@export_range(0.2, 3.0) var glint_sec: float = 1.1
@export_group("Nodes")
@export var shape: CanvasItem
@export var gradient: CanvasItem
@export var glow: CanvasItem
@export var trophy: TextureRect
@export var frame: CanvasItem
@export var name_label: Label
@export var entry_label: Label
@export var bank_label: Label
@export var bank_caption: Label
## Gold plate of a row that can be entered (looks only, the row takes the press).
@export var go_button: Button
## Missing chips of a row that cannot be entered, in place of the plate.
@export var lack_label: Label
@export var progress: ProgressBar

var fee: int = 0
var _material: ShaderMaterial
var _tween: Tween


func _ready() -> void:
	if trophy.material is ShaderMaterial:
		_material = (trophy.material as ShaderMaterial).duplicate() as ShaderMaterial
		trophy.material = _material
	button_down.connect(play_glint)


## `balance` decides the state: enough chips = open, otherwise disabled with the shortfall;
## `next` marks the cheapest fee the player cannot pay yet (it gets the progress bar).
func setup(look: CupLook, p_fee: int, seats: int, balance: int, next: bool) -> void:
	fee = p_fee
	var open := balance >= p_fee
	var dim := 1.0 if open else locked_dim
	disabled = not open
	name_label.text = look.title
	entry_label.text = tr("Взнос %s") % Cards.chips(p_fee)
	bank_label.text = Cards.chips(p_fee * seats)
	bank_caption.text = tr("банк · %s") % Cards.seats_word(seats)
	go_button.visible = open
	lack_label.visible = not open
	lack_label.text = "" if open else tr("Не хватает\n%s") % Cards.chips(p_fee - balance)
	progress.visible = next
	progress.value = clampf(float(balance) / maxf(float(p_fee), 1.0), 0.0, 1.0)
	shape.self_modulate = _dimmed(look.bg_bottom, dim)
	gradient.self_modulate = _dimmed(Color(look.bg_top, 1.0), dim)
	glow.self_modulate = _dimmed(Color(look.accent, 0.55), dim)
	frame.self_modulate = _dimmed(Color(look.accent, 0.85 if open else 0.6), dim)
	name_label.self_modulate = _dimmed(look.accent, dim)
	entry_label.self_modulate = _dimmed(Color.WHITE, dim)
	bank_label.self_modulate = _dimmed(Color.WHITE, dim)
	bank_caption.self_modulate = _dimmed(Color.WHITE, dim)
	if look.texture != null:
		trophy.texture = look.texture
	if _material == null:
		_material = trophy.material as ShaderMaterial
	if _material != null:
		_material.set_shader_parameter("metal_dark", look.metal_dark)
		_material.set_shader_parameter("metal_light", look.metal_light)
		_material.set_shader_parameter("metal_mix", look.metal_mix)
		_material.set_shader_parameter("dim", dim)
		_material.set_shader_parameter("atlas_region", _atlas_region(trophy.texture))


## The texture's region inside its atlas as (x, y, w, h) in 0..1; the whole texture for a plain one.
func _atlas_region(texture: Texture2D) -> Vector4:
	var atlas := texture as AtlasTexture
	if atlas == null or atlas.atlas == null:
		return Vector4(0.0, 0.0, 1.0, 1.0)
	var size := Vector2(atlas.atlas.get_size())
	if size.x <= 0.0 or size.y <= 0.0:
		return Vector4(0.0, 0.0, 1.0, 1.0)
	var r := atlas.region
	return Vector4(r.position.x / size.x, r.position.y / size.y, r.size.x / size.x, r.size.y / size.y)


## Colour darkened in RGB only, its alpha stays.
func _dimmed(color: Color, amount: float) -> Color:
	return Color(color.r * amount, color.g * amount, color.b * amount, color.a)


## A soft glint crosses the cup once, after `delay` seconds (not on a cup that cannot be entered).
func play_glint(delay: float = 0.0) -> void:
	if _material == null or not is_inside_tree() or disabled:
		return
	if _tween != null:
		_tween.kill()
	_material.set_shader_parameter("glint_pos", -1.0)
	_tween = create_tween()
	if delay > 0.0:
		_tween.tween_interval(delay)
	_tween.tween_callback(func() -> void: _material.set_shader_parameter("glint_pos", -0.3))
	_tween.tween_method(func(v: float) -> void: _material.set_shader_parameter("glint_pos", v),
		-0.3, 1.3, glint_sec).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_tween.tween_callback(func() -> void: _material.set_shader_parameter("glint_pos", -1.0))
