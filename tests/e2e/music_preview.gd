extends CenterContainer

const NightTable := preload("res://src/game/scenes/app_root/night_table.gd")

@onready var music: NightTable = $Music
@onready var sfx: TableSfx = $TableSfx
@onready var status: Label = $Panel/Rows/Status
@onready var modes: Array[Button] = [$Panel/Rows/Table, $Panel/Rows/Low, $Panel/Rows/Watch]
@onready var switches: Array[Button] = [%Bed, %Pulse, %Guitar, %Bass]


func _ready() -> void:
	%Response.toggled.connect(_toggle_response)
	for i in modes.size():
		modes[i].pressed.connect(_select.bind(i))
	for i in switches.size():
		switches[i].disabled = false
		switches[i].button_pressed = true
		switches[i].pressed.connect(_toggle.bind(i))
	_select(NightTable.Mode.TABLE)


func _select(mode: int) -> void:
	music.table(1 if mode == NightTable.Mode.LOW else -1, mode == NightTable.Mode.WATCH)
	for i in modes.size():
		modes[i].theme_type_variation = &"NoirGoldButton" if i == mode else &"NoirGhostButton"


func _toggle_response(active: bool) -> void:
	music.response_enabled = active
	music.transition()


func _toggle(index: int) -> void:
	music.enabled[index] = float(switches[index].button_pressed)
	music.transition()


func _process(_delta: float) -> void:
	var seconds := int(music.get_playback_position())
	status.text = "%02d:%02d  •  %s" % [floori(seconds / 60.0), seconds % 60,
		"Вскрытие" if not music.reveal_timer.is_stopped() else modes[music.mode].text]


func _reveal() -> void:
	music.reveal()
	await get_tree().create_timer(music.reveal_fade).timeout
	sfx.play(sfx.cues.card_flipped)


func _cue(key: String) -> void:
	sfx.play(sfx.cues.get(key) as SfxCue)
