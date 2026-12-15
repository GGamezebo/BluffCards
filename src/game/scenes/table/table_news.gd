class_name TableNews
extends Control

## A stamp over the felt for a moment everybody must notice: «Блеф!» / «Правда!» when a check
## opens a card, «Последние карты!» when a player's hand empties into the packet (the next player
## must check), «Без карт!» when a player leaves the deal. The screen flashes in the accent colour, rings spread from the player, the stamp slams onto
## the felt, holds and lifts off. Await `play`; texts, colour and places come from the table.

## The stamp hits the felt.
signal ev_slammed

@export var flash: ColorRect
## Tinted with the accent (`self_modulate`); its frame and texts keep their colours.
@export var stamp: Control
@export var title_label: Label
@export var who_label: Label
@export var note_label: Label
## Round panels that spread from the player, tinted with the accent.
@export var rings: Array[Control] = []
@export_group("Look")
## Strongest screen tint at the flash.
@export var flash_alpha: float = 0.28
## Stamp tilt at rest (radians); it slams in from `slam_tilt`.
@export var rest_tilt: float = -0.05
@export var slam_tilt: float = -0.3
## Stamp scale at the start of the slam.
@export var slam_scale: float = 2.1
## Stamp scale when it lifts off.
@export var leave_scale: float = 0.86
## Ring scale at the start and at the end of its spread.
@export var ring_from: float = 0.3
@export var ring_to: float = 3.0
## Free margin between the stamp and the screen edges.
@export var edge_px: float = 12.0
## Gap between the stamp and the area it keeps clear (the packet stays visible).
@export var clear_gap_px: float = 10.0
@export_group("Timing")
@export var flash_sec: float = 0.45
@export var slam_sec: float = 0.34
## The stamp touches the felt (`ev_slammed`) at this share of the slam: its overshoot comes after.
@export_range(0.0, 1.0) var slam_touch_at: float = 0.36
@export var ring_sec: float = 0.8
@export var ring_stagger_sec: float = 0.16
## Everybody reads the news.
@export var hold_sec: float = 1.1
@export var leave_sec: float = 0.28


func _ready() -> void:
	hide()


## The stamp lands just under `keep_clear` (global rect of what must stay visible: the packet, the
## opened card; above it when there is no room below); `focus` = the player's place, where the
## rings spread from. `hold` overrides `hold_sec` for frequent news (negative = `hold_sec`).
func play(title: String, who: String, note: String, accent: Color, keep_clear: Rect2, focus: Vector2, hold: float = -1.0) -> void:
	title_label.text = title
	who_label.text = who
	note_label.text = note
	note_label.visible = not note.is_empty()
	show()
	flash.color = Color(accent, 0.0)
	stamp.self_modulate = accent
	stamp.reset_size()
	var to_local := get_global_transform().affine_inverse()
	var clear := Rect2(to_local * keep_clear.position, keep_clear.size * to_local.get_scale())
	var top := clear.end.y + clear_gap_px
	if top + stamp.size.y > size.y - edge_px:
		top = clear.position.y - clear_gap_px - stamp.size.y
	stamp.pivot_offset = stamp.size * 0.5
	stamp.position = Vector2(
		clampf(clear.get_center().x - stamp.size.x * 0.5, edge_px, maxf(edge_px, size.x - stamp.size.x - edge_px)),
		clampf(top, edge_px, maxf(edge_px, size.y - stamp.size.y - edge_px)))
	stamp.scale = Vector2.ONE * slam_scale
	stamp.rotation = slam_tilt
	stamp.modulate.a = 0.0
	var tween := create_tween().set_parallel(true)
	tween.tween_property(flash, "color:a", flash_alpha, flash_sec * 0.3)
	tween.tween_property(flash, "color:a", 0.0, flash_sec * 0.7).set_delay(flash_sec * 0.3)
	tween.tween_property(stamp, "modulate:a", 1.0, slam_sec * 0.4)
	tween.tween_property(stamp, "scale", Vector2.ONE, slam_sec).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tween.tween_callback(func() -> void: ev_slammed.emit()).set_delay(slam_sec * slam_touch_at)
	tween.tween_property(stamp, "rotation", rest_tilt, slam_sec).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	var point := to_local * focus
	for i in rings.size():
		var ring := rings[i]
		var delay := i * ring_stagger_sec
		ring.self_modulate = accent
		ring.pivot_offset = ring.size * 0.5
		ring.position = point - ring.size * 0.5
		ring.scale = Vector2.ONE * ring_from
		ring.modulate.a = 0.0
		tween.tween_property(ring, "modulate:a", 1.0, ring_sec * 0.1).set_delay(delay)
		tween.tween_property(ring, "scale", Vector2.ONE * ring_to, ring_sec).set_delay(delay) \
			.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		tween.tween_property(ring, "modulate:a", 0.0, ring_sec * 0.7).set_delay(delay + ring_sec * 0.3)
	var leave_at := slam_sec + (hold if hold >= 0.0 else hold_sec)
	tween.tween_property(stamp, "modulate:a", 0.0, leave_sec).set_delay(leave_at)
	tween.tween_property(stamp, "scale", Vector2.ONE * leave_scale, leave_sec).set_delay(leave_at)
	await tween.finished
	hide()
