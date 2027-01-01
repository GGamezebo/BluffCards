extends Node

## Applies the saved `LanguageChoice` as the app starts. Put it first in the tree, before anything that
## puts texts together in code.

@export var language: LanguageChoice


func _enter_tree() -> void:
	if language != null:
		language.ensure_loaded()
