class_name PlatformRouterContext
extends PlatformContext

## App/Platform: picks the shared state of the running platform; the store is picked inside it.

const BRANCHES := {
	"web": "ev.open_web",
	"mobile": "ev.open_mobile",
	"pc": "ev.open_desktop",
}


func _enter() -> void:
	open_branch(BRANCHES)
