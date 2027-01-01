@tool
class_name CardFace
extends Button

## Open card (aged paper of the noir club): big serif rank in the corner (the rank is all that matters in the rules), a small suit,
## a large suit in the middle. Toggle = selected for a move (lifted). Look lives in card_face.tscn.

signal ev_card_toggled(card: int, selected: bool)

@export var card: int = 44:
	set(value):
		card = value
		_refresh()
@export var lift_px: float = 18.0
@export var red: Color = Color("#aa3522")
@export var black: Color = Color("#171411")
@export var suit_textures: Array[Texture2D] = []
@export var rank_label: Label
@export var corner_suit: TextureRect
@export var center_suit: TextureRect
@export var body: Control
@export var paper: TextureRect
@export var ivory: ShaderMaterial
@export var selected_frame: Control
var _lift_tween: Tween


func _ready() -> void:
	toggled.connect(_on_toggled)
	_refresh()


func _refresh() -> void:
	if rank_label == null:
		return
	rank_label.text = Cards.LABELS[Cards.rank_of(card)]
	var color := red if Cards.is_red(card) else black
	rank_label.add_theme_color_override("font_color", color)
	if suit_textures.size() == 4:
		corner_suit.texture = suit_textures[Cards.suit_of(card)]
		center_suit.texture = suit_textures[Cards.suit_of(card)]
	corner_suit.self_modulate = color
	center_suit.self_modulate = color
	_apply_lift()


## Take over another face's corner layout (sizes set by its owner), so a stand-in card matches it.
func match_look(other: CardFace) -> void:
	if rank_label == null or other == null or other.rank_label == null:
		return
	if other.rank_label.has_theme_font_size_override("font_size"):
		rank_label.add_theme_font_size_override("font_size", other.rank_label.get_theme_font_size("font_size"))
	rank_label.horizontal_alignment = other.rank_label.horizontal_alignment
	rank_label.position = other.rank_label.position
	rank_label.size = other.rank_label.size
	corner_suit.position = other.corner_suit.position
	corner_suit.size = other.corner_suit.size
	center_suit.modulate = other.center_suit.modulate
	for side in [SIDE_LEFT, SIDE_TOP, SIDE_RIGHT, SIDE_BOTTOM]:
		center_suit.set_anchor(side, other.center_suit.get_anchor(side))
		center_suit.set_offset(side, other.center_suit.get_offset(side))


## The opened card travels face up. Map its printed features into the hand's layout
## space so the flying card starts with the exact drawing that just left the table.
func blend_to_hand(source: CardFace, target: CardFace, progress: float) -> void:
	var ratio := target.size / source.size
	var src := source.rank_label
	var dst := target.rank_label
	var font_ratio := float(src.get_theme_font_size("font_size")) / dst.get_theme_font_size("font_size")
	rank_label.scale = (src.scale * ratio * font_ratio).lerp(dst.scale, progress)
	rank_label.size = (src.size / font_ratio).lerp(dst.size, progress)
	rank_label.position = (src.position * ratio).lerp(dst.position, progress)
	corner_suit.size = (source.corner_suit.size * ratio).lerp(target.corner_suit.size, progress)
	corner_suit.position = (source.corner_suit.position * ratio).lerp(target.corner_suit.position, progress)
	center_suit.size = (source.center_suit.size * ratio).lerp(target.center_suit.size, progress)
	center_suit.position = (source.center_suit.position * ratio).lerp(target.center_suit.position, progress)
	center_suit.modulate = source.center_suit.modulate.lerp(target.center_suit.modulate, progress)


func set_selected(value: bool) -> void:
	set_pressed_no_signal(value)
	_apply_lift()


func _on_toggled(on: bool) -> void:
	_apply_lift()
	ev_card_toggled.emit(card, on)


func _apply_lift() -> void:
	if body != null:
		var y := -lift_px if button_pressed else 0.0
		if Engine.is_editor_hint() or not is_inside_tree():
			body.position.y = y
		elif not is_equal_approx(body.position.y, y):
			if _lift_tween != null:
				_lift_tween.kill()
			_lift_tween = create_tween()
			_lift_tween.tween_property(body, "position:y", y, 0.16).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	if paper != null:
		paper.material = ivory if button_pressed else null
	if selected_frame != null:
		selected_frame.visible = button_pressed
