class_name SteamContext
extends PlatformContext

## Steam: overlay, achievements and sign-in by ticket come here.


func _enter() -> void:
	set_store("steam")
