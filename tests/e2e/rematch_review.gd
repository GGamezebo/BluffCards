extends "res://tests/e2e/xp_review.gd"

## «Реванш» in the dock of the result, offline: before a call, with a call, waiting, many faces, after the end.
## godot --path . --script res://tests/e2e/rematch_review.gd [-- --sizes=390x844 --only=call,wait] → build/rematch/

const SHOTS := "res://build/rematch"


func _run() -> void:
	DirAccess.make_dir_recursive_absolute(SHOTS)
	_profile.lesson_done = true
	_profile.user_id = "review"
	for size in _sizes:
		root.size = size
		var view := _view(6 if size.x == 1280 else 4, 2, shot(point(7, 100, 250), point(7, 165, 250)))
		view["rematch"] = {"game": view["game"], "state": "offer"}
		var scene := _open(view)
		await create_timer(2.6).timeout
		var home: Rect2 = scene.home_button.get_global_rect()
		for item: Array in [
			["1-offer", {"state": "offer"}],
			["2-call", {"state": "open", "seats": [3], "voted": false, "left": 12.9}],
			["3-wait", {"state": "open", "seats": [3, 0], "voted": true, "left": 9.9}],
			["4-many", {"state": "open", "seats": range(view["seats"].size()), "voted": true, "left": 8.9}],
			["5-started", {"state": "started", "seats": [3, 0], "voted": true, "match": "x"}],
			["6-cancelled", {"state": "open", "seats": [3], "voted": false, "left": 7.9}],
			["7-closed", {"state": "closed"}]]:
			scene.table_view.data["rematch"] = (item[1] as Dictionary).merged({"game": view["game"]})
			scene.match_events.ev_rematch.emit()
			await create_timer(0.1).timeout
			if _wants("glint") and item[0] == "2-call":
				await _save("2-call-glint", size)
			await create_timer(0.6).timeout
			_check(scene.home_button.get_global_rect() == home, "%s moves «На главную»" % item[0])
			await _save(item[0], size)
		await _drop(scene)
	DirAccess.remove_absolute(ProjectSettings.globalize_path(MARKS))
	print("[rematch_review] done, %d wrong" % _bad)
	quit(1 if _bad > 0 else 0)


func _save(label: String, size: Vector2i) -> void:
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("%s/%s-%dx%d.png" % [SHOTS, label, size.x, size.y])
