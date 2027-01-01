class_name TournamentsWindow
extends Control

signal ev_play(mode: String, seats: int)
signal ev_fee_chosen(fee: int, seats: int)

const NAMES := ["Клубная гостиная", "Зелёное сукно", "Синий бархат", "Янтарный зал", "Красная роза", "Чёрный бриллиант"]

# Relative to the blue cloth, in fee order.
const TONES := [Color("496b71"), Color("13895d"), Color("116d9b"), Color("a06025"), Color("962640"), Color("503d71")]

@export var felt: TextureRect
@export var scroll: ScrollContainer
@export var art: TextureRect
@export var title: Label
@export var choices: GridContainer
@export var summary: Label
@export var results: GridContainer
@export var play: Button
@export var info: Button
@export var hint: ResultHint
@export var tilt: Tilt
@export var pictures: Array[Texture2D]

var _profile: PlayerProfile
var _fees: Array[int] = [0]
var _fee := 0
var _transition: Tween
var _material: ShaderMaterial


func _ready() -> void:
	_material = art.material as ShaderMaterial
	for i in choices.get_child_count():
		choices.get_child(i).pressed.connect(_pick.bind(i))
	play.pressed.connect(_enter)
	info.pressed.connect(_show_info)
	art.resized.connect(_fit_panorama)
	visibility_changed.connect(_watch)
	scroll.resized.connect(_fit)
	choices.get_parent().resized.connect(_fit_art)
	_fit()
	_watch()


func _fit() -> void:
	var wide := scroll.size.x >= 1240.0
	var inset := maxi(24, int((scroll.size.x - (1680.0 if wide else 850.0)) * 0.5))
	var margin := scroll.get_child(0) as MarginContainer
	var box := margin.get_child(0) as BoxContainer
	box.vertical = not wide
	art.offset_left = 0.0 if wide else -mini(inset, 24)
	art.offset_right = 0.0 if wide else mini(inset, 24)
	margin.add_theme_constant_override("margin_left", inset)
	margin.add_theme_constant_override("margin_right", inset)
	felt.offset_top = 108.0
	_material.set_shader_parameter("wide", wide or inset > 24)
	var compact := not wide and scroll.size.y < 850.0
	var room := clampf((scroll.size.y - 1040.0) / 340.0, 0.0, 1.0) if not wide else 0.0
	var gap := 4 if compact else 12 + roundi(32 * room)
	box.add_theme_constant_override("separation", gap)
	choices.get_parent().add_theme_constant_override("separation", gap)
	choices.add_theme_constant_override("v_separation", 6 + roundi(8 * room))
	results.add_theme_constant_override("v_separation", roundi(30 * room))
	for button: Button in choices.get_children():
		button.custom_minimum_size.y = 88 + roundi(16 * room)
	play.custom_minimum_size.y = 88 + roundi(32 * room)
	_fit_art()


func _fit_art() -> void:
	var details := choices.get_parent() as VBoxContainer
	var box := details.get_parent() as BoxContainer
	var margin := box.get_parent() as MarginContainer
	var hero := art.get_parent() as Control
	var available := scroll.size.x - 2 * margin.get_theme_constant("margin_left") - 20
	var height := scroll.size.y - details.size.y - box.get_theme_constant("separation")
	height -= margin.get_theme_constant("margin_top") + margin.get_theme_constant("margin_bottom") + 2
	if box.vertical:
		hero.custom_minimum_size = Vector2(0, clampf(height, 168.0, maxf(168.0, available * 0.72)))
	else:
		hero.custom_minimum_size = Vector2(available * 0.48, available * 0.27)


func _fit_panorama() -> void:
	_material.set_shader_parameter("aspect", art.size.x / maxf(art.size.y, 1.0))


func _watch() -> void:
	var active := is_visible_in_tree()
	tilt.watch(self, active)
	set_process(active)
	if active:
		scroll.scroll_vertical = 0
		_animate(art.texture)


func _exit_tree() -> void:
	tilt.watch(self, false)


func _process(_delta: float) -> void:
	_material.set_shader_parameter("lean", tilt.lean)


func _animate(previous: Texture2D) -> void:
	if _transition:
		_transition.kill()
	_material.set_shader_parameter("previous", previous)
	_material.set_shader_parameter("blend", 0.0)
	_material.set_shader_parameter("sweep", -1.0)
	_transition = create_tween()
	_transition.tween_property(_material, "shader_parameter/blend", 1.0, 0.24)
	_transition.tween_method(_shine, 0.1, 1.1, 0.65)


func _shine(value: float) -> void:
	_material.set_shader_parameter("sweep", value)


func setup(profile: PlayerProfile) -> void:
	_profile = profile
	_fees = [0]
	if 6 in profile.paid_sizes():
		var paid := profile.fees.duplicate()
		paid.sort()
		for fee in paid:
			if fee > 0 and _fees.size() < choices.get_child_count():
				_fees.append(fee)
	_pick(maxi(0, _fees.find(_fee)))


func cup_title(fee: int) -> String:
	return tr(NAMES[_fees.find(fee)]) if fee in _fees else ""


func _pick(index: int) -> void:
	if index >= _fees.size():
		return
	hint.hide()
	_fee = _fees[index]
	title.text = NAMES[index]
	var previous := art.texture
	art.texture = pictures[index]
	var tone: Color = TONES[index]
	felt.self_modulate = tone
	_material.set_shader_parameter("tone", tone)
	if previous != art.texture and is_visible_in_tree():
		_animate(previous)
	for i in choices.get_child_count():
		var button := choices.get_child(i) as Button
		button.visible = i < _fees.size()
		if button.visible:
			button.text = Cards.chips(_fees[i]) if i else "Бесплатно"
			button.theme_type_variation = &"NoirHallSelected" if i == index else &"NoirHallFee"
	play.disabled = _profile.balance < _fee
	play.text = tr("Играть за ") + Cards.chips(_fee) if _fee else "Играть бесплатно"
	if play.disabled:
		play.text = tr("Не хватает ") + Cards.chips(_fee - _profile.balance)
	_show_rewards()


func _show_rewards() -> void:
	var places: Array = []
	for entry in _profile.tournament_rewards:
		if int(entry.get("fee", -1)) == _fee:
			places = entry.get("places", [])
			break
	results.visible = places.size() == 6
	summary.visible = not results.visible
	var bank := tr("Банк — %s фишек.") % Cards.chips(_fee * 6)
	if not results.visible:
		summary.text = tr("Призы · ") + Cards.shares_text(_profile.paid_shares(6)) if _fee else tr("За победу +") + Cards.chips(_profile.free_prize("series", 6))
		hint.text = bank if _fee else "Вход бесплатный."
		return
	hint.text = bank + tr("\nВ таблице взнос уже вычтен.") if _fee else "Вход бесплатный.\nВ таблице показаны награды за каждое место."
	for i in 4:
		var row: Dictionary = places[i]
		var net := int(row.net)
		var points := int(row.prestige)
		var start := 3 + i * 3
		(results.get_child(start) as Label).text = str(i + 1) if i < 3 else "4–6"
		var chips := results.get_child(start + 1) as Label
		chips.text = ("+" if net > 0 else "−" if net < 0 else "") + Cards.chips(absi(net))
		chips.theme_type_variation = &"NoirHallLoss" if net < 0 else (&"NoirHallWinner" if i == 0 else &"NoirHallScore")
		(results.get_child(start + 2) as Label).text = "+%d" % points if points else "—"


func _show_info() -> void:
	_show_rewards()
	hint.text += tr("\nБаланс — %s") % Cards.chips(_profile.balance)
	hint.present(info)


func _enter() -> void:
	if _fee == 0:
		ev_play.emit("series", 6)
	elif _profile.balance >= _fee:
		ev_fee_chosen.emit(_fee, 6)
