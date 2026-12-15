class_name SfxCue
extends Resource

## One use of a sound: its recordings and how loud / how high they play. Sound files are normalized,
## so the loudness of each use lives here. A cue played in a series (cards of one deal, cards chosen
## one after another) climbs by `step_semitones` per step, so a run of cards sounds like a run.

enum Order {
	## Another take than last time.
	RANDOM,
	## Take by step: 0 plays the first one (a melody spread over the cards of a series).
	BY_STEP,
}

## Recordings of the same sound; several keep repeated plays alive.
@export var takes: Array[AudioStream] = []
@export var order: Order = Order.RANDOM
## Loudness of this use.
@export_range(-40.0, 12.0, 0.5, "suffix:dB") var volume_db: float = 0.0
## Random ± loudness per play.
@export_range(0.0, 6.0, 0.1, "suffix:dB") var volume_jitter_db: float = 0.0
## Playback speed: above 1 = higher and shorter.
@export_range(0.25, 4.0, 0.01) var pitch: float = 1.0
## Random ± share of `pitch` per play, so repeated presses do not sound mechanical.
@export_range(0.0, 0.5, 0.005) var pitch_jitter: float = 0.0
@export_group("Series")
## Pitch added by every next step of a series (negative = the series sinks).
@export_range(-4.0, 4.0, 0.05, "suffix:semitones") var step_semitones: float = 0.0
## The climb stops after this many steps.
@export_range(0, 60) var max_steps: int = 12
## Plays closer together than this are dropped: a burst of cards stays a rustle, not a roar.
@export_range(0.0, 0.5, 0.005, "suffix:s") var min_gap_sec: float = 0.0


## Pitch of step `step` before the random part.
func pitch_at(step: int) -> float:
	return pitch * pow(2.0, step_semitones * clampi(step, 0, max_steps) / 12.0)


## Index of the take to play at `step`; `last` = the take this cue played before (-1 = none).
func take_at(step: int, last: int) -> int:
	if takes.size() <= 1:
		return takes.size() - 1
	if order == Order.BY_STEP:
		return clampi(step, 0, takes.size() - 1)
	var pick := randi_range(0, takes.size() - 1 if last < 0 else takes.size() - 2)
	return pick + 1 if last >= 0 and pick >= last else pick
