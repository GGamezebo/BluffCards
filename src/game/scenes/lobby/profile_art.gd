class_name ProfileArt
extends Control

## Only the night backdrop follows the device. Artwork with a dedicated large
## portrait uses the same avatar id as the ordinary table portrait.
@export var tilt: Tilt
@export var city: TextureRect
@export var portrait: Portrait
@export var large: TextureRect
@export var illustrations: Dictionary[int, Texture2D] = {}


func _ready() -> void:
	visibility_changed.connect(_watch)
	resized.connect(_fit)
	_fit()
	_watch()


func _fit() -> void:
	if size.y <= 0.0:
		return
	var aspect := size.x / size.y
	(city.material as ShaderMaterial).set_shader_parameter("aspect", aspect)
	# Keep the eyes and hat in view even when the stage is shallow.
	large.anchor_bottom = maxf(1.0, aspect * (0.53 if large.texture == preload("res://assets/art/noir/rewards/magician.png") else 0.78))
	portrait.anchor_bottom = maxf(1.0, aspect * 0.75)


func setup(avatar: int) -> void:
	var id := posmod(avatar, portrait.count)
	large.texture = preload("res://assets/art/noir/rewards/magician.png") if avatar == 1001 else illustrations.get(id)
	large.visible = large.texture != null
	_fit()
	portrait.visible = not large.visible
	if portrait.visible:
		portrait.portrait_id = id


func _exit_tree() -> void:
	tilt.watch(self, false)


func _watch() -> void:
	var active := is_visible_in_tree()
	tilt.watch(self, active)
	set_process(active)
	if active:
		_shift()


func _process(_delta: float) -> void:
	_shift()


func _shift() -> void:
	(city.material as ShaderMaterial).set_shader_parameter("lean", tilt.lean)
