@tool
class_name DevHalls
extends VBoxContainer

## Colours of the tournament halls by eye: a hall, ready reds (`DevSwatch`) and sliders that shift its cloth and its air
## together. It writes into the live `HallPalette`, so an open table changes at once; `stop` gives the game's own colours
## back. The choice stays on this device; the numbers that suit go into `hall_palette.tres` by hand.

@export var palette: HallPalette
## Base of the ready reds.
@export var red_cloth: Color = Color(2.3, 0.42, 0.52)
@export var red_air: Color = Color(2.35, 0.42, 0.5)
## The colours on the buttons are this much brighter than on the dark cloth, to tell them apart.
@export var swatch_light: float = 1.7
## The halls that are not chosen.
@export_range(0.0, 1.0) var dim_others: float = 0.4
@export var save_path: String = "user://dev_halls.cfg"
@export_group("Nodes")
## One `DevSwatch` per hall in ascending fee order.
@export var hall_buttons: Container
@export var reds: Container
## Degrees round the colour wheel, then per cent of the colour's own saturation and brightness.
@export var hue: HSlider
@export var saturation: HSlider
@export var brightness: HSlider
@export var hue_label: Label
@export var saturation_label: Label
@export var brightness_label: Label
@export var reset_button: Button

## Colour of the cloth's light that the tints multiply (`g_light` of the club room).
const LIT := Color(0.118, 0.251, 0.251)
const SECTION := "hall_%d"

## The game's own colours, empty = stopped.
var _cloths: Array[Color] = []
var _airs: Array[Color] = []
## Hall → {red, hue, saturation, brightness}; no entry = the game's own colours.
var _shifts: Dictionary[int, Dictionary] = {}
var _hall := 0


func _ready() -> void:
	if Engine.is_editor_hint():
		return
	for slider: HSlider in [hue, saturation, brightness]:
		slider.value_changed.connect(func(_value: float) -> void: _shift(_shifts.get(_hall, {}).get("red", false)))
		slider.drag_ended.connect(func(_changed: bool) -> void: _save())
	for i in hall_buttons.get_child_count():
		(hall_buttons.get_child(i) as Button).pressed.connect(choose_hall.bind(i))
	for swatch: DevSwatch in reds.get_children():
		_paint(swatch, _shifted(red_cloth, swatch.hue, swatch.saturation, swatch.brightness))
		swatch.pressed.connect(func() -> void:
			_set_sliders(swatch.hue, swatch.saturation, swatch.brightness)
			_shift(true)
			_save())
	reset_button.pressed.connect(func() -> void:
		_shifts.erase(_hall)
		_apply()
		choose_hall(_hall)
		_save())


func start() -> void:
	if not _cloths.is_empty():
		return
	_cloths = palette.cloths.duplicate()
	_airs = palette.airs.duplicate()
	_load()
	_apply()
	choose_hall(_hall)


func stop() -> void:
	if _cloths.is_empty():
		return
	_shifts.clear()
	_apply()
	_cloths.clear()
	_airs.clear()


## -1 = the one chosen before.
func choose_hall(index: int) -> void:
	if index >= 0:
		_hall = index
	for i in hall_buttons.get_child_count():
		var button := hall_buttons.get_child(i) as Button
		button.set_pressed_no_signal(i == _hall)
		button.modulate.a = 1.0 if i == _hall else dim_others
	var kept: Dictionary = _shifts.get(_hall, {})
	_set_sliders(kept.get("hue", 0.0), kept.get("saturation", 100.0), kept.get("brightness", 100.0))


func _set_sliders(degrees: float, rich: float, light: float) -> void:
	hue.set_value_no_signal(degrees)
	saturation.set_value_no_signal(rich)
	brightness.set_value_no_signal(light)
	_tell()


func _shift(red: bool) -> void:
	_shifts[_hall] = {"red": red, "hue": hue.value, "saturation": saturation.value, "brightness": brightness.value}
	_tell()
	_apply()


func _tell() -> void:
	hue_label.text = "%+d°" % int(hue.value) if hue.value != 0.0 else "0°"
	saturation_label.text = "%d%%" % int(saturation.value)
	brightness_label.text = "%d%%" % int(brightness.value)


func _apply() -> void:
	if _cloths.is_empty():
		return
	var cloths := _cloths.duplicate()
	var airs := _airs.duplicate()
	for i: int in _shifts:
		var by := _shifts[i]
		cloths[i] = _shifted(red_cloth if by.red else cloths[i], by.hue, by.saturation, by.brightness)
		airs[i] = _shifted(red_air if by.red else airs[i], by.hue, by.saturation, by.brightness)
	palette.cloths = cloths
	palette.airs = airs
	palette.emit_changed()
	for i in hall_buttons.get_child_count():
		_paint(hall_buttons.get_child(i) as DevSwatch, cloths[i])


func _paint(swatch: DevSwatch, tint: Color) -> void:
	var seen := tint * LIT * swatch_light
	swatch.paint.modulate = Color(seen.r, seen.g, seen.b)


func _load() -> void:
	var file := ConfigFile.new()
	file.load(save_path)
	for i in _cloths.size():
		var section := SECTION % i
		if file.has_section(section):
			_shifts[i] = {"red": bool(file.get_value(section, "red", false)), "hue": float(file.get_value(section, "hue", 0.0)),
				"saturation": float(file.get_value(section, "saturation", 100.0)), "brightness": float(file.get_value(section, "brightness", 100.0))}


func _save() -> void:
	var file := ConfigFile.new()
	for i: int in _shifts:
		for key: String in _shifts[i]:
			file.set_value(SECTION % i, key, _shifts[i][key])
	file.save(save_path)


## The shift is made on the colour the eye sees (tint × light), then turned back into a tint.
func _shifted(tint: Color, degrees: float, rich: float, light: float) -> Color:
	if degrees == 0.0 and rich == 100.0 and light == 100.0:
		return tint
	var seen := tint * LIT
	var out := Color.from_hsv(fposmod(seen.h + degrees / 360.0, 1.0), clampf(seen.s * rich / 100.0, 0.0, 1.0), seen.v * light / 100.0)
	return Color(out.r / LIT.r, out.g / LIT.g, out.b / LIT.b)
