@tool
class_name ClubCard
extends ModalDialog

## Club card of a player: portrait, name, chosen title, level, respect and what the table already shows of
## them, with the two actions under it (friend request, their reactions on / off). «⋯» opens a report:
## a reason and, if wanted, «never again with this player». Leaning the phone moves only the night city behind the person (`Tilt`). It knows no table and no server: the owner passes plain data and listens to `ev_*`.
## Look: club_card.tscn, art `assets/art/noir/club_card/`.

## The gold button: a new request or the consent to theirs.
signal ev_friend
## The square button.
signal ev_reactions
## `block` = the player also does not want to meet them again.
signal ev_report(reason: String, block: bool)

## What the player is to me; UNKNOWN = the server has not said (the button still works).
const NONE := "none"
const SENT := "sent"
const INCOMING := "incoming"
const FRIEND := "friend"
const UNKNOWN := ""

## The shared lean of the device; watched only while the card is on screen.
@export var tilt: Tilt
## Path of the city at a full lean, design px. Its picture is larger than the window by at least this
## (`city.png`: 32 × 18), so no edge ever shows.
@export var city_shift: Vector2 = Vector2(14.0, 9.0)
@export_group("Nodes")
@export var portrait: Portrait
@export var art: Control
@export var city: Control
@export var number_label: Label
@export var name_label: Label
@export var honor_label: Label
@export var level_row: Control
@export var level_label: Label
@export var respect_row: Control
@export var respect_label: Label
@export var cards_row: Control
@export var cards_label: Label
@export var counts_row: Control
@export var minus_divider: Control
@export var minus_row: Control
@export var minus_label: Label
@export var actions: Control
@export var actions_line: Control
@export var friend_button: Button
@export var friend_icon: TextureRect
@export var friend_label: Label
@export var reactions_button: Button
@export var reactions_icon: TextureRect
@export var reactions_label: Label
@export var menu_button: Button
@export var report_dialog: ModalDialog
## One of them is chosen at a time (a `ButtonGroup` of the scene).
@export var report_reasons: Array[Button] = []
@export var block_check: Button
@export var block_mark: Control
@export_group("Icons")
@export var icon_add: Texture2D
@export var icon_sent: Texture2D
@export var icon_done: Texture2D
@export var icon_mute: Texture2D
@export var icon_sound: Texture2D
@export_group("")
## A name wider than this many pixels takes the smaller letters (and may take two lines).
@export var name_width: float = 256.0

var relation: String = UNKNOWN
var muted: bool = false
var _asking: bool = false


func _ready() -> void:
	super._ready()
	if Engine.is_editor_hint():
		return
	visibility_changed.connect(_watch)
	_watch()
	friend_button.pressed.connect(func() -> void: ev_friend.emit())
	reactions_button.pressed.connect(func() -> void: ev_reactions.emit())
	menu_button.pressed.connect(_open_report)
	report_dialog.ev_secondary.connect(report_dialog.close)
	report_dialog.ev_primary.connect(_send_report)
	block_check.toggled.connect(func(on: bool) -> void: block_mark.visible = on)
	for reason in report_reasons:
		reason.pressed.connect(func() -> void: report_dialog.primary_button.disabled = false)


func _exit_tree() -> void:
	if not Engine.is_editor_hint() and tilt != null:
		tilt.watch(self, false)


func _process(_delta: float) -> void:
	_lean()


## Always from a clean sheet: no reason chosen, no block.
func _open_report() -> void:
	for reason in report_reasons:
		reason.set_pressed_no_signal(false)
	block_check.button_pressed = false
	report_dialog.primary_button.disabled = true
	report_dialog.open_dialog("Пожаловаться", "Почему?", "Отправить", "Отмена")


func _send_report() -> void:
	for reason in report_reasons:
		if reason.button_pressed:
			report_dialog.close()
			ev_report.emit(reason.text, block_check.button_pressed)
			return


func _lean() -> void:
	city.offset_transform_position = -tilt.lean * city_shift


## The sensor is read only while the card is seen; a card opened again stands at the lean of the moment.
func _watch() -> void:
	var on := tilt != null and is_visible_in_tree()
	set_process(on)
	if tilt != null:
		tilt.watch(self, on)
	if on:
		_lean()


## `player`: name, avatar, title (words, "" = none), level, respect, cards, minus (sum of the open ones), number (of the member).
## A missing or empty value takes its row away.
func show_player(player: Dictionary) -> void:
	portrait.portrait_id = int(player.get("avatar", 0))
	name_label.text = tr(str(player.get("name", "")))
	name_label.theme_type_variation = &"NoirCardName"
	var font := name_label.get_theme_font("font")
	if font.get_string_size(name_label.text, HORIZONTAL_ALIGNMENT_LEFT, -1, name_label.get_theme_font_size("font_size")).x > name_width:
		name_label.theme_type_variation = &"NoirCardNameLong"
	number_label.text = "№ %s" % player.get("number", "")
	number_label.visible = not str(player.get("number", "")).is_empty()
	%Cups.setup(player.get("cups", {}))
	honor_label.text = str(player.get("title", ""))
	honor_label.visible = not honor_label.text.is_empty()
	var level := int(player.get("level", 0))
	level_row.visible = level > 0
	level_label.text = str(level)
	level_label.theme_type_variation = &"NoirCardLevel" if level < 100 else &"NoirCardLevelLong"
	respect_row.visible = player.has("respect")
	respect_label.text = str(int(player.get("respect", 0)))
	cards_row.visible = player.has("cards")
	cards_label.text = str(int(player.get("cards", 0)))
	var minus := int(player.get("minus", 0))
	minus_row.visible = minus > 0
	minus_label.text = "−%d" % minus
	minus_divider.visible = cards_row.visible and minus_row.visible
	counts_row.visible = cards_row.visible or minus_row.visible


## Which actions exist here: a friend request, the reactions switch, «⋯» with the report.
func set_actions(friend: bool, reactions: bool, moderation: bool) -> void:
	friend_button.visible = friend
	reactions_button.visible = reactions
	actions.visible = friend or reactions
	actions_line.visible = actions.visible
	menu_button.visible = moderation


## `asking` = a request is on its way: no second tap.
func set_relation(state: String, asking: bool = false) -> void:
	relation = state
	_asking = asking
	var settled := state == SENT or state == FRIEND
	friend_button.disabled = asking or settled
	friend_label.text = {SENT: "Заявка\nотправлена", INCOMING: "Принять", FRIEND: "В друзьях"}.get(state, "В друзья")
	friend_label.theme_type_variation = &"NoirCardDoneText" if friend_button.disabled else &"NoirCardGoldText"
	if state == SENT:
		friend_label.theme_type_variation = &"NoirCardDoneTextLong"
	friend_icon.texture = {SENT: icon_sent, FRIEND: icon_done}.get(state, icon_add)
	friend_icon.self_modulate = friend_label.get_theme_color("font_color")
	friend_button.accessibility_name = tr(friend_label.text).replace("\n", " ")


func is_asking() -> bool:
	return _asking


func set_muted(off: bool) -> void:
	muted = off
	reactions_button.set_pressed_no_signal(off)
	reactions_icon.texture = icon_sound if off else icon_mute
	reactions_label.text = "Включить" if off else "Приглушить"
	var words := "Включить реакции игрока" if off else "Выключить реакции игрока"
	reactions_button.tooltip_text = words
	reactions_button.accessibility_name = words


func open_card() -> void:
	open_dialog("BluffCards")


## The card goes with everything opened over it.
func close() -> void:
	report_dialog.hide()
	super.close()


func _apply_tone() -> void:
	super._apply_tone()
	if panel != null:
		panel.theme_type_variation = &"NoirClubCard"
