extends WindowStackManager

func _grab_focus_in(window: Control) -> void:
	if OS.has_feature("mobile"):
		return
	if window is HomeWindow:
		return  # the noir hall has no keyboard focus: hover alone lights its buttons
	if window is JoinWindow:
		window.code_edit.grab_focus()
	else:
		super._grab_focus_in(window)

## Escape closes the foreground dialog before navigating the page underneath it.
func _input(event: InputEvent) -> void:
	for child in get_parent().get_children():
		if child is ModalDialog and child.visible:
			return
	super._input(event)
