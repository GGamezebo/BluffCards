class_name DesktopContext
extends PlatformContext

## Desktop: landscape window, mouse and keyboard. Without a store feature it is the plain build.

const BRANCHES := {
	"steam": "ev.open_steam",
}


func _enter() -> void:
	set_platform("desktop")
	feed_tilt(PointerTilt.new())
	open_branch(BRANCHES)
