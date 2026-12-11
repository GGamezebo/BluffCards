class_name UiSfx
extends Node

## App-wide UI sounds: every button press clicks by its look, a `ModalDialog` rustles in and out.
## Lives in the app root and hooks buttons and dialogs as they enter the tree, so screens carry no
## sound code. Which sound and how loud = `cues`; a sound only one screen makes (a hand card) is an
## `AudioStreamPlayer` of that screen.

const _HOOKED := &"ui_sfx_hooked"

@export var cues: UiSfxCues
var _voices: Array[AudioStreamPlayer] = []
var _next := 0


func _ready() -> void:
	if cues == null:
		cues = UiSfxCues.new()
	var bus := cues.bus if AudioServer.get_bus_index(cues.bus) >= 0 else &"Master"
	for i in maxi(1, cues.voices):
		var voice := AudioStreamPlayer.new()
		voice.bus = bus
		add_child(voice)
		_voices.append(voice)
	get_tree().node_added.connect(_hook)
	_hook_tree(get_tree().root)


func _exit_tree() -> void:
	if get_tree().node_added.is_connected(_hook):
		get_tree().node_added.disconnect(_hook)


## Plays `cue` on a free voice; when all ring, the oldest one is cut.
func play(cue: SfxCue) -> void:
	if cue == null or cue.stream == null or _voices.is_empty():
		return
	var voice := _free_voice()
	voice.stream = cue.stream
	voice.volume_db = cue.volume_db
	voice.pitch_scale = cue.pitch * (1.0 + randf_range(-cue.pitch_jitter, cue.pitch_jitter))
	voice.play()


## Press sound of `button` by its look.
func press_cue(button: BaseButton) -> SfxCue:
	return cues.press_cue(button.theme_type_variation, ThemeDB.get_project_theme())


func _free_voice() -> AudioStreamPlayer:
	for voice in _voices:
		if not voice.playing:
			return voice
	var voice := _voices[_next]
	_next = (_next + 1) % _voices.size()
	return voice


func _hook_tree(node: Node) -> void:
	_hook(node)
	for child in node.get_children():
		_hook_tree(child)


func _hook(node: Node) -> void:
	# Keyed by this instance: a later UiSfx (another run, a test) hooks the node again.
	if node.get_meta(_HOOKED, 0) == get_instance_id():
		return
	if node is BaseButton:
		node.set_meta(_HOOKED, get_instance_id())
		var button := node as BaseButton
		button.pressed.connect(func() -> void: play(press_cue(button)))
	elif node is ModalDialog:
		node.set_meta(_HOOKED, get_instance_id())
		var dialog := node as ModalDialog
		dialog.ev_opened.connect(func() -> void: play(cues.dialog_open))
		dialog.ev_closed.connect(func() -> void: play(cues.dialog_close))
