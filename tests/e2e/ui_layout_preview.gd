extends SceneTree

## Offline visual review: godot --path . --script res://tests/e2e/ui_layout_preview.gd
## Every screen (lobby and its windows, search, room, table, result) on its demo view at phone,
## tablet and PC sizes → build/ui-layout/<screen>-<w>x<h>.png; no server or account is needed.
const SIZES: Array[Vector2i] = [Vector2i(390, 844), Vector2i(768, 1024), Vector2i(1280, 800), Vector2i(1920, 1080)]
const SCREENS: Array[String] = ["lobby", "search", "room", "table", "result"]
## Lobby windows shot after home (home itself is the `lobby` shot).
const LOBBY_WINDOWS: Array[String] = ["tournaments", "friends", "join", "leaders", "account"]

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	DirAccess.make_dir_recursive_absolute("res://build/ui-layout")
	for dimensions in SIZES:
		root.size = dimensions
		for kind in SCREENS:
			var scene: Node = load("res://src/game/scenes/%s/%s.tscn" % [kind, kind]).instantiate()
			root.add_child(scene)
			scene.initialize(scene._default_data())
			await create_timer(0.6).timeout
			await _shot(kind, dimensions)
			if kind == "lobby":
				for window in LOBBY_WINDOWS:
					scene.window_stack.open_stacked_window(scene.get(window + "_window"))
					await create_timer(0.3).timeout
					await _shot("lobby-" + window, dimensions)
			elif kind == "table":
				var view: Dictionary = scene.demo_view.data.duplicate(true)
				view["hand"] = range(39)
				while view["seats"].size() < 10:
					var seat: Dictionary = view["seats"][1].duplicate(true)
					seat["seat"] = view["seats"].size()
					seat["name"] = "Игрок %d" % (view["seats"].size() + 1)
					view["seats"].append(seat)
				scene.match_events.ev_view.emit(view.duplicate(true), [])
				await create_timer(0.3).timeout
				await _shot("table-full", dimensions)
				view["deal"]["phase"] = "open"
				scene.match_events.ev_view.emit(view.duplicate(true), [])
				await create_timer(0.3).timeout
				await _shot("table-open", dimensions)
				await _shot_table_dialogs(scene, dimensions)
			scene.deinit()
			scene.queue_free()
			await process_frame
	quit()

func _shot(label: String, dimensions: Vector2i) -> void:
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("res://build/ui-layout/%s-%dx%d.png" % [label, dimensions.x, dimensions.y])


## Table dialogs and the reactions sheet, each opened the way the table opens it.
func _shot_table_dialogs(table: Node, dimensions: Vector2i) -> void:
	var seat := int((table.table_view.seats()[1] as Dictionary).get("seat", 1))
	var steps: Array = [
		["menu", func() -> void: table.menu_dialog.open_dialog("Меню стола")],
		["player", func() -> void: table._open_player(seat)],
		["leave", func() -> void: table._open_leave()],
		["away", func() -> void: table.away_dialog.open_dialog("Вы отошли", "Два хода подряд пропущены. За вас играет бот, пока вы не вернётесь.", "Я тут")],
		["offline", func() -> void: table.offline_dialog.open_dialog("Связь потеряна", "Возвращаемся к столу. Пока вас нет, за вас ходит бот.")],
		["round", func() -> void: table._open_round()],
		["reactions", func() -> void: table._open_reactions()],
	]
	for step in steps:
		(step[1] as Callable).call()
		await create_timer(0.35).timeout
		await _shot("table-%s" % step[0], dimensions)
		for dialog in [table.menu_dialog, table.player_dialog, table.leave_dialog, table.away_dialog, table.offline_dialog, table.round_dialog]:
			dialog.close()
		table.reactions_sheet.hide()
