class_name AudioChannel
extends RefCounted

## Volume of one audio bus as a player sets it: a level 0..1 (the slider), a mute that keeps the
## level, and the last level above zero to come back to. Pure logic; `AudioLevels` applies it.

## Slider position, 0..1 (1 = the bus's own volume from the bus layout).
var level: float = 1.0
## Silenced by the mute button; `level` stays as it was.
var muted: bool = false
## Last level above zero: the mute button brings a channel at 0 back to it.
var last_level: float = 1.0


## The bus makes sound.
func is_audible() -> bool:
	return not muted and level > 0.0


## Moves the slider. Above zero it also unmutes. `commit` = the value is final (not mid-drag), so it
## becomes the level to return to; a drag that ends at zero keeps the level from before the drag.
func set_level(value: float, commit: bool = true) -> void:
	level = clampf(value, 0.0, 1.0)
	if level > 0.0:
		muted = false
		if commit:
			last_level = level


## A drag ended: its final level above zero becomes the level to return to.
func commit() -> void:
	if level > 0.0:
		last_level = level


## The mute button: mutes an audible channel, unmutes a muted one, brings a channel at 0 back to
## its last level (100% when it never had one).
func toggle() -> void:
	if level <= 0.0:
		level = last_level if last_level > 0.0 else 1.0
		muted = false
	else:
		muted = not muted


func to_dict() -> Dictionary:
	return {"level": level, "muted": muted, "last_level": last_level}


## Restores saved values; anything missing or broken keeps its default.
func from_dict(data: Dictionary) -> void:
	level = clampf(float(data.get("level", level)), 0.0, 1.0)
	muted = bool(data.get("muted", muted))
	last_level = clampf(float(data.get("last_level", last_level)), 0.0, 1.0)
	if last_level <= 0.0:
		last_level = 1.0
