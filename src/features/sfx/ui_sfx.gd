class_name UiSfx
extends SfxPlayer

## App-wide UI sounds: every button press clicks by its look, a `ModalDialog` rustles in and out.
## Lives in the app root and hooks buttons and dialogs as they enter the tree, so screens carry no
## sound code. Which sound and how loud = `cues`. Buttons in the group `OWN_SOUND` stay silent here:
## their screen plays its own sound for them (cards).

const OWN_SOUND := &"own_sound"
const _HOOKED := &"ui_sfx_hooked"

@export var cues: UiSfxCues


func _ready() -> void:
	super._ready()
	if cues == null:
		cues = UiSfxCues.new()
	get_tree().node_added.connect(_hook)
	_hook_tree(get_tree().root)


func _exit_tree() -> void:
	if get_tree().node_added.is_connected(_hook):
		get_tree().node_added.disconnect(_hook)


## Press sound of `button` by its look.
func press_cue(button: BaseButton) -> SfxCue:
	return cues.press_cue(button.theme_type_variation, ThemeDB.get_project_theme())


func _hook_tree(node: Node) -> void:
	_hook(node)
	for child in node.get_children():
		_hook_tree(child)


func _hook(node: Node) -> void:
	# Keyed by this instance: a later UiSfx (another run, a test) hooks the node again.
	if node.get_meta(_HOOKED, 0) == get_instance_id():
		return
	if node is BaseButton:
		if node.is_in_group(OWN_SOUND):
			return
		node.set_meta(_HOOKED, get_instance_id())
		var button := node as BaseButton
		button.pressed.connect(func() -> void: play(press_cue(button)))
	elif node is ModalDialog:
		node.set_meta(_HOOKED, get_instance_id())
		var dialog := node as ModalDialog
		dialog.ev_opened.connect(func() -> void: play(cues.dialog_open))
		dialog.ev_closed.connect(func() -> void: play(cues.dialog_close))
