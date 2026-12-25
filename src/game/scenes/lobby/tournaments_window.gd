class_name TournamentsWindow
extends Control

## «Турниры»: series to one winner. Free tables on 4 or 6 seats, then the club of professionals:
## the player picks the seats and an entry fee; the bank is every seat's fee. Prizes, seat counts
## and shares come from the server catalog in PlayerProfile.

signal ev_play(mode: String, seats: int)
signal ev_fee_chosen(fee: int, seats: int)

@export var free_cards: Array[TableCard] = []
@export var seats_tabs: Segmented
@export var note_label: Label
## Scroll of the whole page; every opening of the window starts at its top.
@export var scroll: ScrollContainer
## Holds the trophy rows: one column on phones, two side by side where they fit.
@export var list: Container
## One `CupRow` per entry fee.
@export var row_scene: PackedScene
## Metal and colours of the trophies, cheapest to dearest.
@export var looks: CupLookSet

## Seconds between the opening sheens of two affordable trophies.
@export_range(0.0, 1.0) var glint_stagger_sec: float = 0.18

var _profile: PlayerProfile
var _sizes: Array[int] = []
## Seats of the paid tables shown in the list; the largest table until the player picks.
var _seats: int = 0


func _ready() -> void:
	for card in free_cards:
		card.ev_play.connect(func(mode: String, seats: int) -> void: ev_play.emit(mode, seats))
	seats_tabs.ev_selected.connect(_on_seats_selected)
	visibility_changed.connect(_on_visibility_changed)


## The page opens at its top, and every trophy the player can enter glints once, one after another.
func _on_visibility_changed() -> void:
	if is_visible_in_tree():
		scroll.scroll_vertical = 0
		_glint_first_open()


func _glint_first_open() -> void:
	var step := 0
	for row in list.get_children():
		if row is CupRow and not (row as CupRow).disabled:
			(row as CupRow).play_glint(float(step) * glint_stagger_sec)
			step += 1


func setup(profile: PlayerProfile) -> void:
	_profile = profile
	for card in free_cards:
		var prize := profile.free_prize(card.mode, card.seats)
		card.set_prize(Cards.chips(prize) if prize > 0 else "")
	var sizes := profile.paid_sizes()
	if sizes != _sizes:
		_sizes = sizes
		var options := PackedStringArray()
		for n in sizes:
			options.append(Cards.seats_word(n))
		seats_tabs.options = options
	if not _seats in _sizes:
		_seats = _sizes.back() if not _sizes.is_empty() else 0
	seats_tabs.select(_sizes.find(_seats))
	_fill()


## Paid table currently picked in the seats switch.
func paid_seats() -> int:
	return _seats


## Name of the trophy listed for this entry fee, as its row shows it; "" when no row has it.
func cup_title(fee: int) -> String:
	for row in list.get_children():
		if row is CupRow and (row as CupRow).fee == fee:
			return (row as CupRow).name_label.text
	return ""


func _on_seats_selected(index: int) -> void:
	if index < 0 or index >= _sizes.size():
		return
	_seats = _sizes[index]
	# Setting the position ends the touch drag: without it a tap of a shaky finger lets the page drift on.
	scroll.scroll_vertical = scroll.scroll_vertical
	_fill()


## Repaints the rows in place, so a profile update keeps the press, the glint and the scroll position.
func _fill() -> void:
	if _profile == null or _seats <= 0:
		note_label.text = ""
		_match_rows(0)
		return
	var note := "Банк — все %s. Призы: %s. Отмена поиска возвращает взнос." % [
		Cards.fees_word(_seats), Cards.shares_text(_profile.paid_shares(_seats))]
	note_label.text = note.replace(" %", "\u00a0%") # a line never breaks between a number and its %
	var fees: Array[int] = _profile.fees.duplicate()
	fees.sort()
	_match_rows(fees.size())
	var next_seen := false
	for i in fees.size():
		var next := not next_seen and _profile.balance < fees[i]
		next_seen = next_seen or next
		(list.get_child(i) as CupRow).setup(looks.look_for(i, fees.size()) if looks != null else CupLook.new(),
			fees[i], _seats, _profile.balance, next)


## Adds or drops rows at the end of the list; the ones already there stay.
func _match_rows(count: int) -> void:
	while list.get_child_count() > count:
		var extra := list.get_child(-1)
		list.remove_child(extra)
		extra.queue_free()
	while list.get_child_count() < count:
		var row := row_scene.instantiate() as CupRow
		list.add_child(row)
		row.pressed.connect(func() -> void: ev_fee_chosen.emit(row.fee, _seats))
