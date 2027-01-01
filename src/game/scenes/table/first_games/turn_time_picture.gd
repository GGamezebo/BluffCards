class_name TurnTimePicture
extends Control

## The picture of Masha's plate about the time of a move: a pocket watch whose hand runs round, and the
## table's own turn plate with its seconds and the melting gold line. The look is in the scene.

@export var hand: Node2D
@export var seconds_label: Label
@export var glow: TurnGlow
## The clock starts this long after the picture appears…
@export var delay_sec: float = 0.9
## …runs this long…
@export var run_sec: float = 2.6
## …and stops with this share of the time left.
@export_range(0.0, 1.0) var left_share: float = 0.2

var _seconds: int = 20


func _ready() -> void:
	_show_left(1.0)
	var run := create_tween()
	run.tween_method(_show_left, 1.0, left_share, run_sec).set_delay(delay_sec)


func setup(seconds: int) -> void:
	_seconds = seconds


func _show_left(share: float) -> void:
	hand.rotation = TAU * (1.0 - share)
	seconds_label.text = tr("· %d с") % ceili(_seconds * share)
	glow.ratio = share
