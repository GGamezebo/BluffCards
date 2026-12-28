class_name GiftSlot
extends VBoxContainer

@export var frame: Panel
@export var picture: TextureRect
@export var mark: TextureRect
@export var price: Label
@export var special: Texture2D


func setup(index: int, gift: ClubGift) -> void:
	var done := index < gift.slot or index == gift.slot and gift.claimed
	var today := index == gift.slot and not gift.claimed
	var next := gift.claimed and index == gift.slot + 1
	mark.visible = done
	if index == 7:
		picture.texture = special
	picture.modulate = Color.WHITE if today else Color(0.48, 0.54, 0.50)
	if index == 7 and not done and not today:
		picture.modulate = Color(0.8, 0.76, 0.68)
	frame.theme_type_variation = &"NoirTicketChest" if today else &"NoirTicket"
	frame.modulate = Color(1.28, 1.2, 1.0) if today else Color.WHITE if next else Color(0.77, 0.77, 0.77)
	price.modulate = Color(1.25, 1.08, 0.65) if today else Color.WHITE
	price.text = str(gift.amounts[index - 1])
