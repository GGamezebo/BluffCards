class_name MobileContext
extends PlatformContext

## What phones have in common: the gyroscope. The system is picked inside.

const BRANCHES := {
	"android": "ev.open_android",
	"ios": "ev.open_ios",
}


func _enter() -> void:
	feed_tilt(GyroTilt.new())
	open_branch(BRANCHES)
