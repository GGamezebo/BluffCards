extends SceneTree

const Fixture = preload("res://tests/cases/test_club_gift.gd")
const OUT := "res://build/club_gift"
const GOALS := [["bluff5", "bluff", 5, 0, 5], ["catch3", "catch", 3, 0, 10], ["win1", "win", 1, 0, 15]]

var _sizes: Array[Vector2i] = [Vector2i(320, 568), Vector2i(390, 844), Vector2i(1280, 800)]
var _contracts: DailyContracts = load("res://src/common/contracts/daily_contracts.tres")
var _profile: PlayerProfile = load("res://src/common/player_profile.tres")


func _initialize() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--sizes="):
			_sizes.clear()
			for item in arg.trim_prefix("--sizes=").split(","):
				_sizes.append(Vector2i(int(item.get_slice("x", 0)), int(item.get_slice("x", 1))))
	_run.call_deferred()


func _run() -> void:
	DirAccess.make_dir_recursive_absolute(OUT)
	_profile.signed_in = true
	_profile.named = true
	_profile.visited = true
	_profile.lesson_done = true
	_profile.completed_games = 9
	_profile.user_id = "review"
	for dimensions in _sizes:
		root.size = dimensions
		_day([5, 2, 0], "closed")
		var scene: Node = load("res://src/game/scenes/lobby/lobby.tscn").instantiate()
		var gift: ClubGift = scene.gift_dialog.gift
		gift.clear()
		scene.gift_dialog.tilt = Tilt.new()
		root.add_child(scene)
		scene.initialize(scene._default_data())
		await create_timer(0.95).timeout
		var card: Control = scene.home_window.quick_cards[0]
		var before := card.get_global_rect()
		gift.apply_snapshot(Fixture.snapshot(2))
		await create_timer(0.7).timeout
		print("[gift] ", dimensions, " table shift ", card.get_global_rect().position - before.position)
		await _shot("menu", dimensions)
		scene.home_window.gift_button.pressed.emit()
		await create_timer(0.4).timeout
		await _shot("ready", dimensions)
		scene.gift_dialog.tilt.lean = Vector2(1, -1)
		await process_frame
		await _shot("lean", dimensions)
		scene.gift_dialog.tilt.lean = Vector2.ZERO
		gift.set_state(ClubGift.State.RETRY)
		await _shot("retry", dimensions)
		gift.apply_snapshot(Fixture.snapshot(2))
		var dialog: GiftDialog = scene.gift_dialog
		dialog.primary_button.pressed.emit()
		gift.apply_snapshot(Fixture.snapshot(3, true))
		dialog.events.ev_club_gift_result.emit(dialog._token, 10)
		await create_timer(0.42).timeout
		await _shot("flight", dimensions)
		await create_timer(0.55).timeout
		await _shot("claimed", dimensions)
		dialog.close()
		await _shot("menu-done", dimensions)
		dialog.open_gift(scene.app_bar.balance_label)
		await create_timer(0.32).timeout
		await _shot("reopened", dimensions)
		gift.apply_snapshot(Fixture.snapshot(6, false, 4))
		await _shot("final", dimensions)
		gift.apply_snapshot(Fixture.snapshot(7, true, 4))
		await _shot("done", dimensions)
		scene.queue_free()
		await process_frame
	quit()


func _day(have: Array, chest: String, goals: Array = GOALS) -> void:
	_contracts.reset()
	var list := []
	for i in goals.size():
		var g: Array = goals[i]
		list.append({"id": g[0], "kind": g[1], "need": g[2], "min": g[3], "coins": g[4], "have": have[i]})
	_contracts.apply({"day": "2026-12-27", "rev": 1, "now": 0, "ends": 31336000, "goals": list, "chest": {"coins": 10, "state": chest}})


func _shot(label: String, dimensions: Vector2i) -> void:
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("%s/%s-%dx%d.png" % [OUT, label, dimensions.x, dimensions.y])
