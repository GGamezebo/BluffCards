class_name AndroidContext
extends PlatformContext

## Android: the system «Назад» and leaving the app. The store is picked inside; without one it is a plain APK.

const BRANCHES := {
	"google_play": "ev.open_google_play",
	"rustore": "ev.open_rustore",
}


func _enter() -> void:
	set_platform("android")
	var tree := Engine.get_main_loop() as SceneTree
	tree.root.go_back_requested.connect(_on_back)
	if root_events != null:
		root_events.ev_exit.connect(tree.quit)
	open_branch(BRANCHES)


func deinit() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	tree.root.go_back_requested.disconnect(_on_back)
	if root_events != null:
		root_events.ev_exit.disconnect(tree.quit)
	super.deinit()


## The system «Назад» is the same cancel as Escape and the gamepad's B: every screen already answers it.
func _on_back() -> void:
	for pressed in [true, false]:
		var event := InputEventAction.new()
		event.action = &"ui_cancel"
		event.pressed = pressed
		Input.parse_input_event(event)
