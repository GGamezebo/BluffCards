class_name GooglePlayContext
extends PlatformContext

## Google Play: sign-in, billing, install referrer and pushes of Google come here.


func _enter() -> void:
	set_store("google_play")
