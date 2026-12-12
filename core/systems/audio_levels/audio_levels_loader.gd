extends Node

## Applies the saved `AudioLevels` as the app starts. Put it before any autoplaying player in the
## tree: players start on entering the tree, and this runs first, so a muted bus is never heard.

@export var levels: AudioLevels


func _enter_tree() -> void:
	if levels != null:
		levels.ensure_loaded()
