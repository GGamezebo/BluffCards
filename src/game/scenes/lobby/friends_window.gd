class_name FriendsWindow
extends Control

## «Друзья и компании»: pick several friends and call them to a new room, open a company's room
## by its permanent code, add recent opponents as friends. Friends play only with friends and bots.

signal ev_refresh
signal ev_create_room(invite_ids: Array)
signal ev_open_company(company_id: String)
signal ev_manage_company(company: Dictionary, social: Dictionary)
signal ev_gather_company(company_id: String, invite_ids: Array)
signal ev_new_company(member_ids: Array)
signal ev_add_friend(user_id: String)

const MAX_GUESTS := 5

@export var tabs: Segmented
@export var list: VBoxContainer
@export var tile_scene: PackedScene
@export var empty_label: Label
@export var main_button: Button
@export var new_company_button: Button

var _data: Dictionary = {}
var _invited: Array[String] = []
var _tab: int = 0
var incoming := 0
var online_count := 0
var _online_ids := {}
const MANAGE := preload("res://src/game/scenes/lobby/manage_company.tscn")
const INVITE := preload("res://src/game/scenes/lobby/invite_friend.tscn")
var _accepting := {}


func _ready() -> void:
	tabs.ev_selected.connect(func(index: int) -> void:
		_tab = index
		_render()
	)
	main_button.pressed.connect(func() -> void: ev_create_room.emit(_invited.duplicate()))
	new_company_button.pressed.connect(func() -> void: ev_new_company.emit(_invited.duplicate()))


func on_window_enter() -> void:
	var previous := _tab
	if incoming > 0 or online_count > 0:
		_tab = 0
		tabs.select(0)
		(list.get_parent() as ScrollContainer).scroll_vertical = 0
	if previous != _tab or list.get_child_count() == 1:
		_render()
	ev_refresh.emit()


func setup(data: Dictionary) -> void:
	if data.is_empty():
		_accepting.clear()
	var previous := _data
	_data = data.duplicate(true)
	var requests := []
	var online := []
	var offline := []
	var sent := []
	var friends := {}
	_online_ids.clear()
	for f: Dictionary in _data.get("friends", []):
		match int(f.get("state", 0)):
			2: requests.append(f)
			1: sent.append(f)
			0:
				friends[str(f["id"])] = true
				if f.get("online", false):
					online.append(f)
					_online_ids[str(f["id"])] = true
				else:
					offline.append(f)
	incoming = requests.size()
	online_count = online.size()
	for id: String in _data.get("company_online", []):
		if not friends.has(id):
			_online_ids[id] = true
	_data["friends"] = requests + online + offline + sent
	_invited = _invited.filter(func(id: String) -> bool: return friends.has(id))
	# Presence and request updates mutate the current snapshot in place.
	if previous != _data or is_same(data, previous) or data.is_empty():
		_render()


func set_presence(id: String, connected: bool) -> void:
	var changed := false
	var active: Array = _data.get_or_add("company_online", [])
	if id.is_empty():
		changed = not active.is_empty()
		active.clear()
	elif not connected and active.has(id):
		active.erase(id)
		changed = true
	elif connected and not active.has(id):
		for company: Dictionary in _data.get("companies", []):
			if id in company.get("members", []):
				active.append(id)
				changed = true
				break
	for f: Dictionary in _data.get("friends", []):
		if (id.is_empty() or id == f["id"]) and int(f.get("state", 0)) == 0 and bool(f.get("online", false)) != connected:
			f["online"] = connected
			changed = true
	if changed:
		setup(_data)


func _render() -> void:
	for child in list.get_children():
		if child == empty_label:
			continue
		list.remove_child(child)
		child.queue_free()
	var count := 0
	match _tab:
		0:
			for f in _data.get("friends", []):
				count += 1
				_add_friend_tile(f)
		1:
			for c in _data.get("companies", []):
				count += 1
				_add_company_tile(c)
		2:
			for r in _data.get("recent", []):
				count += 1
				var tile := _tile()
				tile.setup(str(r["id"]), str(r["name"]), "Недавний соперник · добавить в друзья", "+")
				tile.ev_tile_pressed.connect(func(key: String) -> void: ev_add_friend.emit(key))
	empty_label.visible = count == 0
	empty_label.text = ["Соберите свой стол\nСоздайте комнату и отправьте друзьям ссылку.",
		"Ваша постоянная компания\nСоздайте комнату, в которую удобно возвращаться.",
		"Знакомства начинаются за столом\nПосле игры здесь появятся ваши соперники."][_tab]
	new_company_button.visible = _tab == 1 or (_tab == 0 and not _invited.is_empty())
	new_company_button.text = tr("Сохранить компанию · %d") % _invited.size() if not _invited.is_empty() else tr("Создать компанию")
	main_button.text = tr("Позвать выбранных · %d") % _invited.size() if not _invited.is_empty() else tr("Создать комнату")


func _add_company_tile(company: Dictionary) -> void:
	var tile := _tile()
	var members: Array = company.get("members", [])
	var targets: Array[String] = []
	for id: String in members:
		if _online_ids.has(id) and not targets.has(id):
			targets.append(id)
	var subtitle := tr("%s · %d чел.") % [company["code"], members.size() + 1]
	if not targets.is_empty():
		subtitle = tr("%s · %d в сети") % [company["code"], targets.size()]
	tile.setup(str(company["id"]), str(company["name"]), subtitle, "→" if targets.is_empty() else "")
	tile.ev_tile_pressed.connect(func(key: String) -> void: ev_open_company.emit(key))
	if company.has("owner"):
		tile.badge_label.hide()
		var manage := MANAGE.instantiate() as Button
		tile.get_node("Margin/Row").add_child(manage)
		manage.accessibility_name = tr("Управление · %s") % company["name"]
		manage.pressed.connect(func() -> void: ev_manage_company.emit(company, _data))
	if not targets.is_empty():
		var gather := INVITE.instantiate() as Button
		tile.get_node("Margin/Row").add_child(gather)
		gather.text = "Собрать"
		gather.accessibility_name = tr("Собрать · %s") % company["name"]
		gather.pressed.connect(func() -> void: ev_gather_company.emit(tile.key, targets.duplicate()))


func _add_friend_tile(f: Dictionary) -> void:
	var id := str(f["id"])
	var state := int(f.get("state", 0))
	var tile := _tile()
	match state:
		0:
			var picked := _invited.has(id)
			var online := "В сети" if bool(f.get("online", false)) else "Не в сети"
			tile.setup(id, str(f["name"]), "Выбран для приглашения" if picked else online, "✓" if picked else "+", picked)
			if picked or _invited.size() < MAX_GUESTS:
				tile.ev_tile_pressed.connect(_toggle_invite)
			else:
				tile.setup(id, str(f["name"]), "Все места заняты", "—", false)
			if f.get("online", false) and _invited.is_empty():
				var invite := INVITE.instantiate() as Button
				tile.get_node("Margin/Row").add_child(invite)
				invite.accessibility_name = tr("Позвать %s") % tr(str(f["name"]))
				invite.pressed.connect(func() -> void: ev_create_room.emit([id]))
				tile.subtitle_label.add_theme_color_override("font_color", Color("71d9ab"))
		1:
			tile.setup(id, str(f["name"]), "Заявка отправлена", "…")
			tile.disabled = true
		2:
			tile.setup(id, str(f["name"]), "Принять заявку", "✓")
			tile.disabled = _accepting.has(id)
			tile.ev_tile_pressed.connect(func(key: String) -> void:
				if _accepting.has(key):
					return
				_accepting[key] = true
				tile.disabled = true
				ev_add_friend.emit(key))


## Apply the confirmed state even if the following list refresh fails.
func finish_request(id: String, state: String) -> bool:
	if not _accepting.erase(id):
		return false
	if state == "friend":
		for f: Dictionary in _data.get("friends", []):
			if f["id"] == id:
				f["state"] = 0
	setup(_data)
	return true


func _toggle_invite(id: String) -> void:
	if _invited.has(id):
		_invited.erase(id)
	elif _invited.size() < MAX_GUESTS:
		_invited.append(id)
	_render()


func _tile() -> Tile:
	var tile := tile_scene.instantiate() as Tile
	list.add_child(tile)
	return tile
