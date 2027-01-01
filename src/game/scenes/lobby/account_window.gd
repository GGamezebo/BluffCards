class_name AccountWindow
extends Control

## The portrait and level occupy separate rows. On short screens the account actions scroll.

signal ev_rename
## The portrait: choose another character.
signal ev_avatar
## The title line: choose what the others see.
signal ev_title
## The card of the level: the way through the levels and their prizes.
signal ev_club_bonus
signal ev_path
signal ev_settings
signal ev_link
signal ev_collection
signal ev_trophies(editing: bool)

const TILE = preload("res://src/game/scenes/lobby/showcase_tile.tscn")
const PASS = preload("res://src/game/scenes/lobby/pass_panel.gd")
var trophies: Dictionary = {}
var featured: Array[String] = []

## Height of the art per unit of width (the approved picture: 852 × 690).
@export var art_ratio: float = 690.0 / 852.0
## The art never gets lower than this on a short screen, px.
@export var min_art_height: float = 470.0
## From this height on the rows stand with air between them, px.
@export var tall_from: float = 1340.0
## On a lower art the name takes the middle look at once: the moon stays clear of it, px.
@export var low_art: float = 480.0
@export_group("Nodes")
@export var scroll: ScrollContainer
@export var box: VBoxContainer
@export var stage: Control
@export var art: ProfileArt
@export var back_button: Button
@export var balance_label: Label
@export var prestige_label: Label
@export var name_label: Label
@export var rename_button: Button
@export var title_button: Button
@export var title_label: Label
@export var title_chevron: Control
@export var respect_label: Label
@export var path_label: Label
@export var club_button: Button
@export var level_button: Button
@export var level_number: Label
@export var xp_label: Label
@export var experience: XpBar
@export var prestige_need: Label
@export var person_button: Button
@export var path_margin: MarginContainer
@export var section: Control
@export var info: Control
## Soft edges of the cloth and of the art, only where they do not reach the sides of the screen.
@export var wide_only: Array[CanvasItem] = []


func _ready() -> void:
	%Gear.pressed.connect(ev_settings.emit)
	%Edit.pressed.connect(ev_trophies.emit.bind(true))
	%Trophies.pressed.connect(ev_trophies.emit.bind(false))
	%Collection.pressed.connect(ev_collection.emit)
	%SaveProgress.pressed.connect(ev_link.emit)
	resized.connect(_inset)
	_inset()
	scroll.resized.connect(_fit)
	box.minimum_size_changed.connect(_fit)
	_fit()
	club_button.pressed.connect(ev_club_bonus.emit)
	level_button.pressed.connect(func() -> void: ev_path.emit())
	title_button.pressed.connect(func() -> void: ev_title.emit())
	person_button.pressed.connect(func() -> void: ev_avatar.emit())
	rename_button.pressed.connect(func() -> void: ev_rename.emit())


func _inset() -> void:
	var tall := size.y >= tall_from
	section.custom_minimum_size.y = 96.0 if tall else 56.0
	for item in wide_only:
		item.visible = size.x > 800.0
	var margin := maxf(0.0, (size.x - 760.0) * 0.5)
	scroll.offset_left = margin
	scroll.offset_right = -margin


## The art as tall as its shape asks, less when the rest would not fit on the screen.
func _fit() -> void:
	var width := scroll.size.x
	if width <= 0.0:
		return
	var full := roundf(width * art_ratio)
	var rest := box.get_combined_minimum_size().y - stage.custom_minimum_size.y
	stage.custom_minimum_size.y = clampf(scroll.size.y - rest, minf(min_art_height, full), full)
	_fit_name()


## The largest look in which the name stands in one line beside the pencil; a longer one takes two lines.
func _fit_name() -> void:
	var room := scroll.size.x * (info.anchor_right - info.anchor_left) - rename_button.get_combined_minimum_size().x
	var looks: Array[StringName] = [&"NoirProfileName", &"NoirProfileNameMid"]
	if stage.custom_minimum_size.y < low_art:
		looks.remove_at(0)
	for look in looks:
		if _name_width(look) <= room:
			_dress_name(look, 0.0)
			return
	_dress_name(&"NoirProfileNameLong", minf(room, _name_width(&"NoirProfileNameLong") + 2.0))


func _name_width(look: StringName) -> float:
	var font := get_theme_font(&"font", look)
	return font.get_string_size(tr(name_label.text), HORIZONTAL_ALIGNMENT_LEFT, -1, get_theme_font_size(&"font_size", look)).x


## `width` above 0 = lines wrap at it.
func _dress_name(look: StringName, width: float) -> void:
	name_label.theme_type_variation = look
	name_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART if width > 0.0 else TextServer.AUTOWRAP_OFF
	name_label.custom_minimum_size.x = width


func setup(profile: PlayerProfile) -> void:
	art.setup(profile.avatar)
	balance_label.text = Cards.chips_short(profile.balance)
	balance_label.tooltip_text = Cards.chips(profile.balance)
	_showcase(profile)
	prestige_label.text = Cards.chips_short(profile.prestige)
	%Title.text = tr("Профиль")
	name_label.text = profile.display_name
	name_label.tooltip_text = profile.display_name
	var title := profile.club_title()
	title_button.visible = not profile.owned_titles().is_empty()
	title_button.disabled = not profile.title_choice
	title_chevron.visible = profile.title_choice
	title_label.text = title if not title.is_empty() else tr("Без титула")
	respect_label.text = Cards.chips(profile.respect)
	var need := profile.level_xp_need
	club_button.visible = profile.club_bonus > 0
	if club_button.visible:
		path_label.add_theme_font_size_override("font_size", 32)
	else:
		path_label.remove_theme_font_size_override("font_size")
	club_button.text = "+%d%%" % profile.club_bonus
	level_number.text = str(profile.level)
	level_number.theme_type_variation = &"NoirProfileLevelLong" if profile.level >= 100 else &"NoirProfileLevel"
	level_button.accessibility_name = tr("Путь игрока, уровень %d") % profile.level
	xp_label.text = "%s / %s XP" % [Cards.chips(profile.level_xp), Cards.chips(need)] if need > 0 else tr("Максимум")
	experience.setup(profile.level_xp, need)
	prestige_need.visible = need > 0 and profile.level_prestige_need > profile.prestige
	xp_label.theme_type_variation = &"NoirCaption" if prestige_need.visible else &"NoirProfileXp"
	if prestige_need.visible:
		prestige_need.text = tr("Престиж %d / %d") % [profile.prestige, profile.level_prestige_need]
	%SaveProgress.visible = profile.provider == "guest"
	_fit()


func _showcase(profile: PlayerProfile) -> void:
	var previous := trophies.duplicate()
	var previous_keys := featured.duplicate()
	trophies.clear()
	var total := 0
	for fee in CupShelf.FEES:
		var count := int(profile.cups.get(str(fee), 0))
		if count > 0:
			total += count
			trophies["cup:%d" % fee] = [CupShelf.trophy(fee), "×%d" % count]
	var owned: Array = profile.season_pass.get("owned", [])
	var medals := 0
	for key: String in owned:
		if key.begins_with("badge:"):
			medals += 1
			trophies[key] = [PASS.MEDAL, tr("Сезон ") + key.get_slice(":", 1)]
	%TrophiesCount.text = Cards.trophy_totals(total, medals)
	%CollectionCount.text = Cards.reward_count(owned.size())
	%Collection.visible = not profile.season_pass.is_empty()
	section.visible = not trophies.is_empty()
	%Shelf.visible = section.visible
	featured.clear()
	for key in profile.equipped("showcase").split(",", false):
		if trophies.has(key) and key not in featured and featured.size() < 3:
			featured.append(key)
	if featured.is_empty():
		for key: String in trophies:
			featured.append(key)
			if featured.size() == 3:
				break
	if previous_keys == featured and previous == trophies:
		return
	for child in %Shelf.get_children():
		child.queue_free()
	for key in featured:
		var tile := trophy_tile(key)
		tile.pressed.connect(ev_trophies.emit.bind(true))
		%Shelf.add_child(tile)


func trophy_tile(key: String) -> Button:
	var tile := TILE.instantiate() as Button
	tile.get_node("Art").texture = trophies[key][0]
	tile.get_node("Count").text = trophies[key][1]
	tile.accessibility_name = (tr("Кубок ") + key.get_slice(":", 1) + " " if key.begins_with("cup:") else "") + trophies[key][1]
	return tile
