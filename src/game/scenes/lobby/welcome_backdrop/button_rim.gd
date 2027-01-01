class_name ButtonRim
extends ColorRect

## The bright outline that says «this cloud is a button» (the offer of the welcome): a glint runs on it with
## the lean of the device. Lies on the button under its tail; the glow around lives in `WelcomeBackdrop`,
## where it lights the smoke.

@export var tilt: Tilt
## 1 = the main button, less = a quieter one.
@export_range(0.0, 1.0) var power: float = 1.0


func _ready() -> void:
	self_modulate.a = power
	resized.connect(_fit)
	visibility_changed.connect(_watch)
	_fit()
	_watch()


func _exit_tree() -> void:
	tilt.watch(self, false)


func _process(_delta: float) -> void:
	(material as ShaderMaterial).set_shader_parameter("lean", tilt.lean)


func _fit() -> void:
	(material as ShaderMaterial).set_shader_parameter("box", size)


func _watch() -> void:
	tilt.watch(self, is_visible_in_tree())
	set_process(is_visible_in_tree())
