class_name CupShelf
extends MarginContainer

const FEES := [0, 100, 500, 2500, 10000, 50000]
const LOOKS = preload("res://src/game/scenes/lobby/cup/cup_looks.tres")
const FREE = preload("res://assets/art/noir/trophy.webp")


static func trophy(fee: int) -> Texture2D:
	var index := FEES.find(fee)
	return FREE if index <= 0 else LOOKS.looks[index - 1].texture


func setup(cups: Dictionary) -> void:
	var has_cups := false
	for i in FEES.size():
		var count := int(cups.get(str(FEES[i]), 0))
		var slot := $Row.get_child(i) as Control
		slot.visible = count > 0
		if count <= 0:
			continue
		has_cups = true
		(slot.get_node("Cup") as TextureRect).texture = trophy(FEES[i])
		(slot.get_node("Count") as Label).text = "×%d" % count
	visible = has_cups
