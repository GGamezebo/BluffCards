extends TestCase

## Player name: the lobby asks for it once after the first sign-in, «Аккаунт» changes it,
## the server's verdict closes the dialog or shows why the name is refused.

var _names: Array = []
var _suggests: int = 0


func _open(profile: PlayerProfile) -> Node:
	var viewport := SubViewport.new()
	viewport.size = Vector2i(720, 1280)
	tree.root.add_child(viewport)
	var scene: Node = load("res://src/game/scenes/lobby/lobby.tscn").instantiate()
	# A private profile: the shared player_profile.tres must stay untouched for other cases.
	scene.profile = profile
	viewport.add_child(scene)
	scene.initialize(scene._default_data())
	_names.clear()
	_suggests = 0
	scene.online_events.ev_set_name.connect(_on_set_name)
	scene.online_events.ev_suggest_name.connect(_on_suggest)
	for i in 3:
		await tree.process_frame
	return scene


func _close(scene: Node) -> void:
	scene.online_events.ev_set_name.disconnect(_on_set_name)
	scene.online_events.ev_suggest_name.disconnect(_on_suggest)
	scene.deinit()
	scene.get_parent().queue_free()
	await tree.process_frame


func _on_set_name(player_name: String) -> void:
	_names.append(player_name)


func _on_suggest() -> void:
	_suggests += 1


func _guest() -> PlayerProfile:
	var profile := PlayerProfile.new()
	profile.apply({"user_id": "u1", "name": "Хитрый Лис", "named": false})
	return profile


func test_first_sign_in_asks_for_a_name_once() -> void:
	var profile := _guest()
	var scene := await _open(profile)
	var dialog: ModalDialog = scene.name_dialog
	expect(dialog.visible, "a fresh guest is asked for a name")
	expect_eq(scene.name_edit.text, "Хитрый Лис", "the server's random name is offered")
	scene.name_edit.text = "  "
	dialog.ev_primary.emit()
	expect(_names.is_empty(), "an empty name is not sent")
	expect(scene.name_error.visible, "an empty name explains itself")
	scene.name_edit.text = "  Маша "
	dialog.ev_primary.emit()
	expect_eq(_names, ["Маша"], "the trimmed name goes to the server")
	expect(dialog.primary_button.disabled, "no double send while the server answers")
	scene.online_events.ev_name_failed.emit("Такое имя нельзя")
	expect(dialog.visible, "a refused name keeps the dialog open")
	expect_eq(scene.name_error.text, "Такое имя нельзя", "the reason is shown")
	expect(not dialog.primary_button.disabled, "the player can try again")
	profile.display_name = "Маша"
	profile.named = true
	profile.emit_changed()
	scene.online_events.ev_name_saved.emit("Маша")
	expect(not dialog.visible, "a saved name closes the dialog")
	profile.emit_changed()
	expect(not dialog.visible, "profile updates do not ask again")
	await _close(scene)


func test_named_player_renames_from_account() -> void:
	var profile := _guest()
	profile.apply({"named": true, "name": "Маша"})
	var scene := await _open(profile)
	var dialog: ModalDialog = scene.name_dialog
	expect(not dialog.visible, "a named player is not asked")
	var account: AccountWindow = scene.account_window
	expect_eq(account.name_line.value_text, "Маша", "account shows the name")
	account.rename_button.pressed.emit()
	expect(dialog.visible, "«Изменить имя» opens the dialog")
	expect_eq(scene.name_edit.text, "Маша", "the current name is prefilled")
	scene.name_random_button.pressed.emit()
	expect_eq(_suggests, 1, "↻ asks the server for a random name")
	scene.online_events.ev_name_suggested.emit("Ловкая Сова")
	expect_eq(scene.name_edit.text, "Ловкая Сова", "the suggestion fills the field")
	scene.name_edit.text_submitted.emit(scene.name_edit.text)
	expect_eq(_names, ["Ловкая Сова"], "Enter saves the name")
	await _close(scene)


func test_standalone_lobby_does_not_ask() -> void:
	var scene := await _open(PlayerProfile.new())
	expect(not scene.name_dialog.visible, "no sign-in, no question (F6 run)")
	await _close(scene)
