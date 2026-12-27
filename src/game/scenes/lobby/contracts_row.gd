class_name ContractsRow
extends Button

## «Контракты дня» at the foot of the hero art: envelope, a diamond per goal, chevron; the whole row opens
## the window. While the chest waits to be opened a soft light passes over the envelope.

@export var contracts: DailyContracts
@export_group("Nodes")
@export var gems: GemRow
@export var envelope: Control
@export var glow: CanvasItem
@export_group("Feel")
@export var glint_every_sec: float = 2.6
@export var glint_sec: float = 0.9
@export var glint_scale: float = 1.08

## The first time the row stands in the menu, right after the lesson.
@export var arrive_sec: float = 0.6
@export var arrive_from: float = 0.86

var _glint: Tween


func _ready() -> void:
	contracts.changed.connect(_render)
	visibility_changed.connect(_wake)
	_render()


func _exit_tree() -> void:
	contracts.changed.disconnect(_render)


func _render() -> void:
	gems.show_done(contracts.done(), true)
	accessibility_name = "Контракты дня · %d/%d" % [contracts.done().count(true), contracts.goals.size()]
	_wake()


## Here it is: the row swells into place once, with a light over the envelope.
func arrive() -> void:
	pivot_offset = size * 0.5
	var tween := create_tween().set_parallel()
	tween.tween_property(self, "modulate:a", 1.0, arrive_sec * 0.5).from(0.0)
	tween.tween_property(self, "scale", Vector2.ONE, arrive_sec).from(Vector2.ONE * arrive_from).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	if _glint == null:
		tween.tween_property(glow, "modulate:a", 0.0, glint_sec).from(1.0).set_delay(arrive_sec * 0.5)


func _wake() -> void:
	var on := contracts.can_open_chest() and is_visible_in_tree()
	if on == (_glint != null):
		return
	if _glint != null:
		_glint.kill()
		_glint = null
	glow.modulate.a = 0.0
	envelope.scale = Vector2.ONE
	if not on:
		return
	_glint = create_tween().set_loops().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_glint.tween_property(glow, "modulate:a", 1.0, glint_sec * 0.4)
	_glint.parallel().tween_property(envelope, "scale", Vector2.ONE * glint_scale, glint_sec * 0.4)
	_glint.tween_property(glow, "modulate:a", 0.0, glint_sec * 0.6)
	_glint.parallel().tween_property(envelope, "scale", Vector2.ONE, glint_sec * 0.6)
	_glint.tween_interval(glint_every_sec)
