class_name QuickReactions
extends VBoxContainer

## «Частые»: the reactions the player really uses most, one tap each. Round chips for emotions and
## throws, pills for phrases; the owner passes the keys (`ReactionUsage.top_*`) and hears the pick.
## Used by the reactions sheet and by the side panel of wide screens.

## A chip or a phrase was tapped: `kind` emoji / phrase / throw.
signal ev_pick(kind: String, id: int)

@export var icons_box: Container
@export var phrases_grid: GridContainer
@export var chip_scene: PackedScene
@export var phrase_scene: PackedScene
## Phrases per row.
@export_range(1, 3) var phrase_columns: int = 2


## Rebuilds the chips for `icons` and `phrases` (`kind:id` keys); keys the set has no picture or
## text for are skipped.
func setup(icons: Array[String], phrases: Array[String], reactions: ReactionSet) -> void:
	_clear(icons_box)
	_clear(phrases_grid)
	phrases_grid.columns = phrase_columns
	for key in icons:
		var kind := ReactionUsage.kind_of(key)
		var id := ReactionUsage.id_of(key)
		var picture := reactions.icon(kind, id)
		if picture == null:
			continue
		var chip := chip_scene.instantiate() as Button
		icons_box.add_child(chip)
		chip.icon = picture
		chip.pressed.connect(ev_pick.emit.bind(kind, id))
	for key in phrases:
		var id := ReactionUsage.id_of(key)
		var line := reactions.text(ReactionUsage.kind_of(key), id)
		if line.is_empty():
			continue
		var option := phrase_scene.instantiate() as Button
		phrases_grid.add_child(option)
		option.text = line
		option.pressed.connect(ev_pick.emit.bind("phrase", id))


static func _clear(box: Node) -> void:
	for child in box.get_children():
		box.remove_child(child)
		child.queue_free()
