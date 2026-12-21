extends HBoxContainer

## Only cards already made public by the reveal or by a completed four.
func present(reveal: Dictionary, four: bool, recipient: String) -> void:
	var card := int(reveal.get("card", -1))
	visible = four or card >= 0
	if not visible:
		return
	var count := 4 if four else 1
	$Fan.custom_minimum_size.x = 96 + 40 * (count - 1)
	for i in $Fan.get_child_count():
		var face := $Fan.get_child(i) as CardFace
		face.visible = i < count
		if not face.visible:
			continue
		face.card = 48 + i if four else card
		face.mouse_filter = Control.MOUSE_FILTER_IGNORE
		face.pivot_offset = Vector2(48, 134)
		face.rotation = 0.09 * (i - (count - 1) * 0.5)
		face.position = Vector2(i * 40, 16)
		face.modulate.a = 0.0
		var arrival := face.create_tween().set_parallel()
		arrival.tween_property(face, "modulate:a", 1.0, 0.18).set_delay(i * 0.06)
		arrival.tween_property(face, "position:y", 4.0, 0.28).set_delay(i * 0.06).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	$Result.text = "Ира  −1" if four else recipient
	$Result.modulate = Color("ff9485") if four else Color.WHITE
