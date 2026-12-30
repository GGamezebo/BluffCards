class_name CupShelf
extends HBoxContainer

const FEES := [0, 100, 500, 2500, 10000, 50000]
const LOOKS = preload("res://src/game/scenes/lobby/cup/cup_looks.tres")
const FREE = preload("res://assets/art/noir/trophy.webp")


static func trophy(fee: int) -> Texture2D:
	var index := FEES.find(fee)
	return FREE if index <= 0 else LOOKS.looks[index - 1].texture


func setup(cups: Dictionary) -> void:
	for i in FEES.size():
		var count := int(cups.get(str(FEES[i]), 0))
		var slot := get_child(i)
		var icon := slot.get_child(0) as TextureRect
		icon.texture = trophy(FEES[i])
		icon.modulate = Color.WHITE if count else Color(0.52, 0.52, 0.52, 0.56)
		(slot.get_child(1) as Label).text = str(count) if count else "—"
