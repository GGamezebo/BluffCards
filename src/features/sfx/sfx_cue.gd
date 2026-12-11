class_name SfxCue
extends Resource

## One use of a sound: the file and how loud / how high it plays. Sound files are normalized,
## so the loudness of each use lives here.

@export var stream: AudioStream
## Loudness of this use.
@export_range(-40.0, 12.0, 0.5, "suffix:dB") var volume_db: float = 0.0
## Playback speed: above 1 = higher and shorter.
@export_range(0.25, 4.0, 0.01) var pitch: float = 1.0
## Random ± share of `pitch` per play, so repeated presses do not sound mechanical.
@export_range(0.0, 0.5, 0.01) var pitch_jitter: float = 0.0
