extends TextureRect

## The receiver lights up as the card turns face up, stays red through the
## flight and releases the queue after the cards land.
signal ev_done

@export_range(0.0, 1.0) var power: float = 0.80
@export var start_color: Color = Color.WHITE
@export var end_color: Color = Color("#d53732")
@export var rise_sec: float = 0.3
@export_range(0.4, 0.5) var fade_sec: float = 0.45

var fading := false
var _tween: Tween


func _ready() -> void:
	hide()


func is_shining() -> bool:
	return visible


func shine() -> void:
	stop()
	self_modulate = Color(start_color, 0.0)
	show()
	_tween = create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_tween.tween_property(self, "self_modulate", Color(end_color, power), rise_sec)


func fade() -> void:
	if not visible or fading:
		return
	fading = true
	if _tween != null:
		_tween.kill()
	_tween = create_tween()
	_tween.tween_property(self, "self_modulate:a", 0.0, fade_sec).set_trans(Tween.TRANS_SINE)
	_tween.tween_callback(stop)


func stop() -> void:
	if _tween != null:
		_tween.kill()
		_tween = null
	fading = false
	if visible:
		hide()
		ev_done.emit()
