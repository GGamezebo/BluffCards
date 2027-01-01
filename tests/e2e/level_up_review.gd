extends SceneTree

## «Новый уровень» offline: the approved picture, every shape of the window, its appearing frame by frame, the city
## at the ends of its path. godot --path . --script res://tests/e2e/level_up_review.gd
## [-- --sizes=390x844,1280x800 --only=mock,none,many] → build/level-up/<shot>-<w>x<h>.png
## `mock` = the data of .claude/plans/progress/refs/level-up-title.png: --sizes=852x1846 --only=mock, then
## python .claude/utils/compare_level_up.py. The window stands over the live result, as in a game.

const OUT := "res://build/level-up"
## Moments of the show, sec.
const MOMENTS: Array[float] = [0.15, 0.3, 0.45, 0.55, 0.7, 0.85, 1.0, 1.2, 1.4, 1.6]

var _sizes: Array[Vector2i] = [Vector2i(320, 568), Vector2i(390, 844), Vector2i(1280, 800)]
var _only: PackedStringArray = []
var _tilt := Tilt.new()


func _initialize() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--sizes="):
			_sizes.clear()
			for item in arg.trim_prefix("--sizes=").split(","):
				_sizes.append(Vector2i(int(item.get_slice("x", 0)), int(item.get_slice("x", 1))))
		elif arg.begins_with("--only="):
			_only = arg.trim_prefix("--only=").split(",")
	if "--web-font" in OS.get_cmdline_user_args():
		var theme := load("res://src/ui/theme/noir_theme.tres") as Theme
		for look: String in ["NoirBubbleLabel", "NoirTagline"]:
			(theme.get_font("font", look) as SystemFont).font_names = PackedStringArray()
	_run.call_deferred()


static func title(id: String, level: int) -> Dictionary:
	return {"key": "title:" + id, "level": level, "caption": "Новый титул", "words": PlayerProfile.title_name(id), "action": "Применить", "picture": null}


## A real prize as `RewardShow` passes it.
static func prize(key: String, level: int) -> Dictionary:
	var looks := load("res://src/common/rewards/reward_set.tres") as RewardSet
	var look := looks.look_of(key.get_slice(":", 0))
	var id := key.get_slice(":", 1)
	return {"key": key, "level": level, "caption": look.caption, "words": look.words(id), "action": look.action, "sign": look.picture(id),
		"picture": null if look.on_portrait else look.picture(id), "preview": look.preview}


func _run() -> void:
	DirAccess.make_dir_recursive_absolute(OUT)
	var profile: PlayerProfile = load("res://src/common/player_profile.tres")
	profile.lesson_done = true
	profile.user_id = "review"
	profile.signed_in = true
	profile.named = true
	var one: Array[Dictionary] = [title("sharper", 10)]
	var long := title("sharper", 100)
	long["words"] = "Непревзойдённый мастер блефа"
	var long_one: Array[Dictionary] = [long]
	var many: Array[Dictionary] = [title("novice", 3), title("sharper", 10), title("virtuoso", 20), title("legend", 50)]
	for item in many:
		if str(item["words"]).is_empty():
			item["words"] = "Гроссмейстер блефа"
	var looked: Array[Dictionary] = [{"key": "back:deco", "level": 12, "caption": "Новая рубашка", "words": "Ар-деко", "action": "", "picture": load("res://assets/art/noir/level_up/emblem_fan.webp")}]
	var no_rewards: Array[Dictionary] = []
	for size in _sizes:
		root.size = size
		var under: Node = load("res://src/game/scenes/result/result.tscn").instantiate()
		root.add_child(under)
		under.initialize({})
		var window: LevelUp = load("res://src/ui/dialogs/level_up/level_up.tscn").instantiate()
		window.tilt = _tilt
		window.hide()
		root.add_child(window)
		await create_timer(0.3).timeout
		await _still(window, "mock", size, ["Новый уровень", 10, 1, one])
		for lean: Array in [["left", Vector2.LEFT], ["right", Vector2.RIGHT], ["up", Vector2.UP], ["down", Vector2.DOWN]]:
			if _wanted("tilt"):
				window.open("Новый уровень", 10, 1, one)
				window.finish()
				_tilt.lean = lean[1]
				await _shot("tilt-" + lean[0], size)
				_tilt.lean = Vector2.ZERO
		await _still(window, "none", size, ["Новый уровень", 7, 1, no_rewards])
		await _still(window, "hundred", size, ["Новый уровень", 100, 22, long_one])
		await _still(window, "man", size, ["Новый уровень", 20, 4, one])
		await _still(window, "picture", size, ["Новый уровень", 12, 1, looked])
		var wink: Array[Dictionary] = [prize("emoji:wink", 7)]
		var phrase: Array[Dictionary] = [prize("phrase:your_move", 3)]
		var two: Array[Dictionary] = [prize("title:sharper", 10), prize("throw:cake", 10)]
		var all: Array[Dictionary] = [prize("title:guest", 2), phrase[0], prize("title:regular", 5), wink[0], two[0], two[1]]
		await _still(window, "wink", size, ["Новый уровень", 7, 1, wink])
		await _still(window, "phrase", size, ["Новый уровень", 3, 1, phrase])
		if _wanted("said"):
			window.open("Новый уровень", 3, 1, phrase)
			window.finish()
			await create_timer(0.8).timeout # The bubble pops a moment after the window.
			await _shot("said", size)
		await _still(window, "all", size, ["Новые награды", 0, 1, all])
		if _wanted("heap"):
			var chips := (load("res://src/common/rewards/reward_set.tres") as RewardSet).look_of("chips")
			var heap: Array[Dictionary] = []
			for level in range(1, 101):
				heap.append({"key": "chips:l%d" % level, "level": level, "caption": chips.caption, "words": "+25 фишек", "action": "",
					"sign": chips.picture(""), "picture": chips.picture(""), "preview": null})
			await _still(window, "heap", size, ["Новые награды", 0, 1, heap])
			window.strip.scroll_horizontal = 5000
			await _shot("heap-middle", size)
		if _wanted("ten"):
			window.open("Новый уровень", 10, 1, two)
			window.finish()
			for i in 5:
				await _shot("ten-%d" % i, size)
				await create_timer(0.24).timeout
			window._pick(0)
			await _shot("ten-title", size)
			window.close()
			await create_timer(0.3).timeout
		await _still(window, "many", size, ["Новый уровень", 50, 1, many])
		await _still(window, "waiting", size, ["Новые награды", 0, 7, many])
		if _wanted("saving"):
			window.open("Новый уровень", 10, 1, one)
			window.finish()
			window.primary.pressed.emit()
			await _shot("saving", size)
			window.fail("Не сохранилось. Попробуйте ещё раз")
			await _shot("error", size)
		if _wanted("show"):
			window.open("Новый уровень", 10, 1, one)
			for at in MOMENTS:
				# The tween is moved by hand: every machine takes the same frames.
				window._tween.pause()
				window._tween.custom_step(at - window._tween.get_total_elapsed_time())
				await _shot("show-%03d" % roundi(at * 100.0), size)
		window.queue_free()
		under.queue_free()
		await process_frame
	quit()


func _wanted(shot: String) -> bool:
	return _only.is_empty() or shot in _only


func _still(window: LevelUp, shot: String, size: Vector2i, args: Array) -> void:
	if _wanted(shot):
		window.open(args[0], args[1], args[2], args[3])
		window.finish()
		await _shot(shot, size)


func _shot(shot: String, size: Vector2i) -> void:
	for i in 4:
		await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("%s/%s-%dx%d.png" % [OUT, shot, size.x, size.y])
