class_name TiltLayers
extends Control

## A picture made of layers that shift against each other as the phone is leaned (`Tilt`), like a view
## through a window: the far ones follow the lean, the one with depth 0 lies on the glass, a negative depth
## stands before it. The layers are its children, drawn to fit each other with no lean; every layer gets its
## own path as a margin, so no edge ever shows. The picture is cut off at the edges of this node.

@export var tilt: Tilt
## Path of a layer of depth 1 at a full lean, design px.
@export var shift: Vector2 = Vector2(24.0, 14.0)
@export_group("Layers")
## From the farthest to the nearest.
@export var layers: Array[Control] = []
## Depth of each layer: 1 = the farthest.
@export var depths: Array[float] = []


func _ready() -> void:
	clip_contents = true
	for i in layers.size():
		var path := (shift * depths[i]).abs()
		layers[i].offset_transform_enabled = true
		layers[i].offset_left -= path.x
		layers[i].offset_right += path.x
		layers[i].offset_top -= path.y
		layers[i].offset_bottom += path.y
	visibility_changed.connect(_watch)
	_watch()


func _exit_tree() -> void:
	tilt.watch(self, false)


func _process(_delta: float) -> void:
	for i in layers.size():
		layers[i].offset_transform_position = -tilt.lean * shift * depths[i]


func _watch() -> void:
	tilt.watch(self, is_visible_in_tree())
	set_process(is_visible_in_tree())
