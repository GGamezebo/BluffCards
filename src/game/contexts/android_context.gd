class_name AndroidContext
extends PlatformContext

## Android: Google Play / RuStore services (sign-in, share sheet, pushes) come with the store build.


func _enter() -> void:
	if platform_caps != null:
		platform_caps.platform = "android"
		platform_caps.share_sheet = false
	feed_tilt(GyroTilt.new())
	var tree := Engine.get_main_loop() as SceneTree
	tree.root.go_back_requested.connect(_on_back)
	if root_events != null:
		root_events.ev_exit.connect(tree.quit)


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
