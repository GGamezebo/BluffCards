class_name DevContext
extends HfsmBoundEntity

## App/Dev: the only gate to the dev tools. A debug build or one exported with the feature `dev` mounts
## App/Dev/DevTools; a store build never loads its scene. Nothing else in the game knows of them.


func sync_hfsm(hfsm: HFSM) -> void:
	super.sync_hfsm(hfsm)
	if OS.is_debug_build() or OS.has_feature("dev"):
		add_event("ev.open_dev")
