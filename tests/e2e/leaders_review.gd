extends SceneTree

## Screenshots of «Лидеры» in every state of the approved mock-up, no server:
## godot --path . --script res://tests/e2e/leaders_review.gd [-- --sizes=390x844,1280x800]
## → build/leaders-review/<state>-<w>x<h>.png

const Demo := preload("res://tests/e2e/leaders_demo.gd")
const OUT := "res://build/leaders-review"
## name: [tab, scope, me, prestige, level]
const STATES := {
	"season": [0, 0, "far", 349, 37], "streak": [1, 0, "far", 349, 37], "mastery": [2, 0, "far", 349, 37], "hall": [3, 0, "far", 349, 37], "rich": [4, 0, "far", 349, 37],
	"top": [0, 0, "top", 980, 64], "none": [0, 0, "none", 0, 12], "friends": [0, 1, "far", 349, 100],
	"empty": [0, 0, "empty", 0, 1],
	"qualifying": [2, 0, "none", 0, 1],
}

func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	DirAccess.make_dir_recursive_absolute(OUT)
	var sizes: PackedStringArray = ["390x844", "360x640", "768x1024", "1280x800", "1920x1080"]
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--sizes="):
			sizes = arg.trim_prefix("--sizes=").split(",")
	for text in sizes:
		root.size = Vector2i(int(text.get_slice("x", 0)), int(text.get_slice("x", 1)))
		var lobby: Node = load("res://src/game/scenes/lobby/lobby.tscn").instantiate()
		root.add_child(lobby)
		lobby.initialize(lobby._default_data())
		var window: LeadersWindow = lobby.leaders_window
		lobby.window_stack.open_stacked_window(window)
		for state: String in STATES:
			var s: Array = STATES[state]
			lobby.profile.apply({"named": true, "visited": true, "balance": 24500, "avatar": 15, "prestige": s[3], "level": s[4]})
			window.tabs.select(s[0])
			window.scope_switch.select(s[1])
			window.forget()
			window.on_window_enter()
			var board: String = window.boards[s[0]].board
			var data := Demo.answer(board, LeadersWindow.SCOPES[s[1]], s[2])
			if state == "qualifying":
				data.qualification = {"games": 18, "required": 30}
			if s[2] == "empty":
				data.merge({"rows": [], "me": null, "goal": null}, true)
			window.setup(data)
			await create_timer(0.35).timeout
			await RenderingServer.frame_post_draw
			root.get_texture().get_image().save_png("%s/%s-%s.png" % [OUT, state, text])
		lobby.deinit()
		lobby.queue_free()
		await process_frame
	quit()
