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
@export var list: VBoxContainer
@export var row_scene: PackedScene

var _profile: PlayerProfile
var _sizes: Array[int] = []
## Seats of the paid tables shown in the list; the largest table until the player picks.
var _seats: int = 0


func _ready() -> void:
	for card in free_cards:
		card.ev_play.connect(func(mode: String, seats: int) -> void: ev_play.emit(mode, seats))
	seats_tabs.ev_selected.connect(_on_seats_selected)


func setup(profile: PlayerProfile) -> void:
	_profile = profile
	for card in free_cards:
		var prize := profile.free_prize(card.mode, card.seats)
		card.set_prize("Победителю %s фишек" % Cards.chips(prize) if prize > 0 else "")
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


func _on_seats_selected(index: int) -> void:
	if index < 0 or index >= _sizes.size():
		return
	_seats = _sizes[index]
	_fill()


func _fill() -> void:
	for child in list.get_children():
		list.remove_child(child)
		child.queue_free()
	if _profile == null or _seats <= 0:
		note_label.text = ""
		return
	note_label.text = "Банк — все %s. Призы: %s. Отмена поиска возвращает взнос." % [
		Cards.fees_word(_seats), Cards.shares_text(_profile.paid_shares(_seats))]
	for fee in _profile.fees:
		var row := row_scene.instantiate() as Tile
		list.add_child(row)
		var enough := _profile.balance >= fee
		row.setup(str(fee), "Взнос %s" % Cards.chips(fee), "Банк %s фишек · %s" % [Cards.chips(fee * _seats), Cards.seats_word(_seats)],
			"Войти →" if enough else "Мало фишек")
		row.disabled = not enough
		row.ev_tile_pressed.connect(func(key: String) -> void: ev_fee_chosen.emit(int(key), _seats))
