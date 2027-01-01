class_name PathRow
extends Control

## One row of «Путь игрока»: a piece of the gold line with the mark of its level. Kinds of rows extend it and add what
## stands beside the mark. The whole row is the button; an empty level has none.

signal ev_tapped

@export var axis: Control
@export var number: Label
@export var button: Button
## Turquoise light around the mark of the current level.
@export var mark_glow: CanvasItem
## The rim of the mark with the `shine` shader: one soft glint when the screen opens.
@export var rim: CanvasItem
@export var glint_sec: float = 1.1

## Level of the row, the first one of a range.
var level: int = 0
## The mark reaches this far into the next row, whose line starts under it, px.
@export var overhang: float = 0.0
var _glint: Tween


func _ready() -> void:
	if button != null:
		button.pressed.connect(func() -> void: ev_tapped.emit())


## Middle of the mark from the top of the row, px.
func mark_y() -> float:
	return number.position.y + number.size.y * 0.5


## More air above: small marks one right after another must not touch.
func push_down(px: float) -> void:
	custom_minimum_size.y += px
	for child: Control in get_children():
		if child != axis:
			child.position.y += px


func set_current(on: bool) -> void:
	if mark_glow != null:
		mark_glow.visible = on


func glint() -> void:
	if rim == null:
		return
	if _glint != null:
		_glint.kill()
	_glint = create_tween()
	_glint.tween_property(rim, "material:shader_parameter/way", 1.0, glint_sec).from(0.0).set_trans(Tween.TRANS_SINE).set_delay(0.25)


## The largest of these looks in which the text fits this width in `lines` lines.
static func fit(label: Label, looks: Array[StringName], width: float, lines: int = 1) -> void:
	for look in looks:
		label.theme_type_variation = look
		var font := label.get_theme_font("font")
		var font_size := label.get_theme_font_size("font_size")
		var longest := 0.0
		var words := label.atr(label.text)
		for word in (words.split(" ") if lines > 1 else PackedStringArray([words])):
			longest = maxf(longest, font.get_string_size(word, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x)
		var tall := font.get_multiline_string_size(words, HORIZONTAL_ALIGNMENT_LEFT, width, font_size).y
		if longest <= width and tall <= font.get_height(font_size) * (lines + 0.2):
			return
