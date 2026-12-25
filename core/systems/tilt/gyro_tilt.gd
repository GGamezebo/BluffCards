class_name GyroTilt
extends TiltSource

## The gyroscope of a phone build (project setting `input_devices/sensors/enable_gyroscope`).


func _read(delta: float) -> void:
	tilt.turned(Input.get_gyroscope() * delta, delta)
