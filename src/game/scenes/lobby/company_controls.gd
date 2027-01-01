extends VBoxContainer

## Each action is scoped to the exact company revision the player reviewed.
signal ev_edit(request: Dictionary)

const ROW := preload("res://src/ui/components/tile/tile.tscn")
@onready var rows: VBoxContainer = $Scroll/Rows
@onready var edit: LineEdit = $Name
var panel: ModalDialog
var company: Dictionary
var _names: Dictionary
var _friends: Array
var _owner := false
var _action := ""
var _target := ""


func bind_dialog(dialog: ModalDialog) -> void:
	if panel != null:
		return
	panel = dialog
	panel.ev_primary.connect(_confirm)
	panel.ev_secondary.connect(_secondary)
	$Rename.pressed.connect(_rename)


func open(group: Dictionary, social: Dictionary, me: String) -> void:
	company = group
	_names = social.get("company_names", {})
	_friends = social.get("friends", [])
	_owner = group.owner == me
	_menu()


func check_revision(data: Dictionary) -> void:
	if panel == null or not panel.visible:
		return
	for group: Dictionary in data.get("companies", []):
		if group.id == company.id and group.get("revision", 0) == company.get("revision", 0) and group.members == company.members:
			return
	panel.close()


func _page(action: String, title: String, hint: String, primary: String, secondary: String) -> void:
	_action = action
	_target = ""
	for row in rows.get_children():
		rows.remove_child(row)
		row.queue_free()
	$Scroll.visible = false
	$Scroll.scroll_vertical = 0
	$Rename.visible = _owner and action == ""
	edit.visible = action == "rename"
	panel.open_dialog(title, hint, primary, secondary)


func _row(id: String, label: String, note: String, icon: String) -> Tile:
	var row := ROW.instantiate() as Tile
	rows.add_child(row)
	row.setup(id, label, note, icon)
	$Scroll.show()
	return row


func _menu() -> void:
	var count: int = company.members.size()
	var button := "Выйти из компании"
	if _owner:
		button = "Передать права" if count > 0 else "Закрыть компанию"
	var seats := str(count + 1)
	if count <= FriendsWindow.MAX_GUESTS:
		seats += "/%d" % (FriendsWindow.MAX_GUESTS + 1)
	_page("", company.name, "%s · %s" % [company.code, seats], tr("Добавить друга") if _owner and count < FriendsWindow.MAX_GUESTS else "", button)
	_row("", "Вы", "Владелец" if _owner else "", "").disabled = true
	for id: String in company.members:
		_row(id, _names.get(id, "Игрок"), "Владелец" if id == company.owner else "", "").disabled = true


func _rename() -> void:
	_page("rename", "Новое название", "", "Сохранить", "Назад")
	edit.text = company.name
	edit.grab_focus()
	edit.select_all()


func _choose(transfer: bool) -> void:
	_page("pick", "Передать права" if transfer else "Добавить друга", "", "", "Назад")
	if transfer:
		for id: String in company.members:
			var label := tr(str(_names.get(id, "Игрок")))
			_row(id, label, "", "→").ev_tile_pressed.connect(_select.bind(label, true))
	else:
		for f: Dictionary in _friends:
			if int(f.get("state", 0)) == 0 and not f.id in company.members:
				_row(f.id, f.name, "", "+").ev_tile_pressed.connect(_select.bind(str(f.name), false))
	if rows.get_child_count() == 0:
		panel.open_dialog("Добавить друга", "Нет друзей для добавления", "", "Назад")


func _select(id: String, label: String, transfer: bool) -> void:
	if transfer:
		_page("transfer", tr("Передать права?"), tr("%s станет владельцем. Вы останетесь в компании.") % label, tr("Передать"), tr("Отмена"))
	else:
		_page("add", "Добавить друга?", label, "Добавить", "Отмена")
	_target = id


func _secondary() -> void:
	if not _action.is_empty():
		_menu()
	elif not _owner:
		_page("leave", "Выйти из компании?", company.name, "Выйти", "Отмена")
	elif company.members.is_empty():
		_page("close", "Закрыть компанию?", "Код перестанет действовать.", "Закрыть компанию", "Отмена")
	else:
		_choose(true)


func _confirm() -> void:
	if not panel.visible:
		return
	if _action.is_empty():
		_choose(false)
		return
	if _action == "pick":
		return
	var request := {"company_id": company.id, "revision": company.get("revision", 0), "action": _action}
	if _action == "rename":
		var title := edit.text.strip_edges()
		if title.is_empty():
			edit.grab_focus()
			return
		request["name"] = title
	if not _target.is_empty():
		request["target"] = _target
	panel.close()
	ev_edit.emit(request)
