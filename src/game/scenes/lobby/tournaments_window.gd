class_name TournamentsWindow
extends Control

signal ev_play(mode: String, seats: int)
signal ev_fee_chosen(fee: int, seats: int)

const NAMES := ["Клубная гостиная", "Зелёное сукно", "Синий бархат", "Янтарный зал", "Красная роза", "Чёрный бриллиант"]

@export var scroll: ScrollContainer
@export var art: TextureRect
@export var title: Label
@export var choices: GridContainer
@export var summary: Label
@export var results: GridContainer
@export var play: Button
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
	visibility_changed.connect(_watch)
	scroll.resized.connect(_fit)
	_fit()
	_watch()


func _fit() -> void:
	var inset := maxi(24, int((scroll.size.x - 850.0) * 0.5))
	var margin := scroll.get_child(0) as MarginContainer
	margin.add_theme_constant_override("margin_left", inset)
	margin.add_theme_constant_override("margin_right", inset)
	var width := minf(scroll.size.x - 2 * inset - 20, clampf((scroll.size.y - 515.0) / 0.5625, 440, 790))
	width = maxf(0.0, width)
	art.get_parent().custom_minimum_size = Vector2(width, width * 0.5625)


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
	return NAMES[_fees.find(fee)] if fee in _fees else ""


func _pick(index: int) -> void:
	if index >= _fees.size():
		return
	_fee = _fees[index]
	title.text = NAMES[index]
	var previous := art.texture
	art.texture = pictures[index]
	_material.set_shader_parameter("hall", index)
	if previous != art.texture and is_visible_in_tree():
		_animate(previous)
	for i in choices.get_child_count():
		var button := choices.get_child(i) as Button
		button.visible = i < _fees.size()
		if button.visible:
			button.text = Cards.chips(_fees[i]) if i else "Бесплатно"
			button.theme_type_variation = &"NoirGoldButton" if i == index else &"NoirTab"
	play.disabled = _profile.balance < _fee
	play.text = "Играть за " + Cards.chips(_fee) if _fee else "Играть бесплатно"
	if play.disabled:
		play.text = "Не хватает " + Cards.chips(_fee - _profile.balance)
	_show_rewards()


func _show_rewards() -> void:
	var places: Array = []
	for entry in _profile.tournament_rewards:
		if int(entry.get("fee", -1)) == _fee:
			places = entry.get("places", [])
			break
	results.visible = places.size() == 6
	if not results.visible:
		summary.text = "Призы · " + Cards.shares_text(_profile.paid_shares(6)) if _fee else "За победу +" + Cards.chips(_profile.free_prize("series", 6))
		return
	summary.text = "Банк %s · взнос уже вычтен" % Cards.chips(_fee * 6) if _fee else "Фишки за каждое место"
	for i in 4:
		var row: Dictionary = places[i]
		var net := int(row.net)
		var points := int(row.prestige)
		var start := 3 + i * 3
		(results.get_child(start) as Label).text = str(i + 1) if i < 3 else "4–6"
		(results.get_child(start + 1) as Label).text = ("+" if net > 0 else "−" if net < 0 else "") + Cards.chips(absi(net))
		(results.get_child(start + 2) as Label).text = "+%d" % points if points else "—"


func _enter() -> void:
	if _fee == 0:
		ev_play.emit("series", 6)
	elif _profile.balance >= _fee:
		ev_fee_chosen.emit(_fee, 6)
