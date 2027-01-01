extends VBoxContainer

signal ev_equip(slot: String, key: String)
signal ev_magician

const TITLES := {
	"phrase:bravo": "Браво, маэстро!",
	"back:deco": "Арт-деко",
	"cloth:blue": "Сапфир",
	"throw:star": "Золотой дождь",
	"effect:gold": "Золотой свет",
	"back:casino": "Казино",
	"cloth:wine": "Бордо",
	"avatar:magician": "Иллюзионистка",
}
const MEDAL = preload("res://assets/art/noir/rewards/season_medal.svg")
const ICONS := {
	"back:deco": preload("res://assets/art/noir/backs/art_deco.png"),
	"back:casino": preload("res://assets/art/noir/backs/casino.png"),
	"throw:star": preload("res://assets/art/noir/rewards/club_coin.svg"),
	"avatar:magician": preload("res://assets/art/noir/rewards/magician.png"),
}
var _profile: PlayerProfile
var _steps: Array = []
var _selected := ""
var _inventory := false
var _user_id := ""
var _fx: Tween


func _ready() -> void:
	%Season.pressed.connect(_open.bind(false))
	%Inventory.pressed.connect(_open.bind(true))
	%Use.pressed.connect(_use)
	for i in %Track.get_child_count():
		%Track.get_child(i).pressed.connect(_select.bind(i))


func setup(profile: PlayerProfile) -> void:
	if _user_id != profile.user_id:
		_user_id = profile.user_id
		_selected = ""
		_inventory = false
		%Content.hide()
	_profile = profile
	visible = profile.signed_in and not profile.season_pass.is_empty()
	if visible:
		_refresh()


func show_inventory() -> void:
	_open(true)


func _open(inventory: bool) -> void:
	%Content.visible = true
	_inventory = inventory
	_selected = ""
	_refresh()


func _refresh() -> void:
	var data := _profile.season_pass
	var score := int(data.get("score", 0))
	var owned: Array = data.get("owned", [])
	var catalog: Array = data.get("steps", [])
	var target := int(catalog.back().need) if not catalog.is_empty() else 60
	%Season.text = tr("Сезон %d  ·  %d/%d") % [int(data.get("season", 0)), score, target]
	%Progress.max_value = target
	%Inventory.text = tr("Коллекция  ·  %d") % owned.size()
	%Progress.value = score
	%Progress.visible = not _inventory
	%Hint.text = "Игра +1    ◆    Контракт +2"
	_steps.clear()
	var badges: Array[String] = []
	for key in owned:
		if str(key).begins_with("badge:"):
			badges.append(str(key).get_slice(":", 1))
	for step in catalog:
		if not _inventory or step.key in owned or (str(step.key).begins_with("badge:") and not badges.is_empty()):
			_steps.append(step)
	if _inventory:
		%Hint.text = tr("Медали сезонов · ") + ", ".join(badges) if not badges.is_empty() else "Награды сезона"
		if _steps.is_empty():
			%Hint.text = "Сыграйте две партии для первой награды"
	var pick := 0
	for i in %Track.get_child_count():
		var button := %Track.get_child(i) as Button
		button.visible = i < _steps.size()
		if not button.visible:
			continue
		var key := str(_steps[i].key)
		var label := tr(str(TITLES.get(key, "Медаль")))
		var prefix := "✓ " if key in owned else "%d · " % int(_steps[i].need)
		button.text = label if _inventory else prefix + label
		if _selected == key or (_selected.is_empty() and not _inventory and i > 0 and int(_steps[i-1].need) <= score):
			pick = i
	%Preview.visible = not _steps.is_empty()
	%Description.visible = not _steps.is_empty()
	if not _steps.is_empty():
		_select(pick)


func _select(index: int) -> void:
	if index >= _steps.size():
		return
	if _fx:
		_fx.kill()
	_selected = str(_steps[index].key)
	var kind := _selected.get_slice(":", 0)
	for i in %Track.get_child_count():
		%Track.get_child(i).theme_type_variation = &"NoirGoldButton" if i == index else &"NoirTab"
	var unlocked := _profile.owns(_selected)
	var label := tr(TITLES[_selected]) if TITLES.has(_selected) else tr("Медаль сезона %s") % _selected.get_slice(":", 1)
	%Icon.texture = ICONS.get(_selected, MEDAL)
	%Icon.modulate = Color.WHITE
	%Icon.visible = kind not in ["phrase", "cloth"]
	%Sample.visible = kind == "phrase"
	%Sample.text = label
	%Fabric.color = Color("183b69") if _selected == "cloth:blue" else Color("672638") if kind == "cloth" else Color("0b2526")
	if kind in ["effect", "throw"]:
		_fx = create_tween()
		_fx.tween_property(%Icon, "modulate", Color(2, 1.5, 0.4), 0.35)
		_fx.tween_property(%Icon, "modulate", Color.WHITE, 0.5)
	var names := {"badge":"Сезон","cloth":"Сукно", "back":"Рубашка", "avatar":"Персонаж", "phrase":"Реплика", "throw":"Бросок", "effect":"Вход и победа"}
	%Caption.text = tr(str(names.get(kind, "Кубок"))) + " · " + label
	if kind == "badge" and _inventory:
		%Caption.text = "Медали сезонов"
	%Use.visible = kind != "badge" and not (unlocked and kind in ["phrase", "throw"])
	%Use.disabled = not unlocked or (kind == "avatar" and _profile.avatar == 1001)
	%Use.text = tr("Нужно %d") % int(_steps[index].need)
	if unlocked:
		%Use.text = tr("Снять") if _profile.equipped(kind) == _selected else tr("Выбрано") if %Use.disabled else "Выбрать"


func _use() -> void:
	if not _profile.owns(_selected):
		return
	var kind := _selected.get_slice(":", 0)
	if kind == "avatar":
		ev_magician.emit()
	elif kind in ["cloth", "back", "effect"]:
		ev_equip.emit(kind, "" if _profile.equipped(kind) == _selected else _selected)
