class_name ReactionFxConfig
extends Resource

## Feel of the reactions shown at the table (`ReactionFx`): emotion medallions, the local player's
## phrase bubble and throws across the table. Read live: editor tweaks show at once.

@export_group("Emotion")
## Medallion size: this share of the face's smaller side, clamped to the px range below.
@export_range(0.3, 1.5) var emoji_share: float = 0.9
@export var emoji_min_px: float = 72.0
@export var emoji_max_px: float = 170.0
## The emoji inside the medallion: share of its size.
@export_range(0.4, 1.0) var emoji_inner: float = 0.8
## Pop: 0 → `emoji_peak` → 1 within this time.
@export var emoji_pop_sec: float = 0.28
@export var emoji_peak: float = 1.25
## Sway while it stays: degrees each way (dying down) and the time of one swing.
@export var emoji_wobble_deg: float = 6.0
@export var emoji_wobble_sec: float = 0.35
## It stays this long after the pop, then floats up by `emoji_rise_px` while fading.
@export var emoji_hold_sec: float = 1.4
@export var emoji_rise_px: float = 24.0
@export var emoji_fade_sec: float = 0.35
## Gold ring flash: grows from `ring_from` to `ring_to` of the medallion while it fades.
@export var ring_sec: float = 0.45
@export var ring_from: float = 0.7
@export var ring_to: float = 1.7
## Soft gold glow behind the medallion: size (× medallion) and peak alpha.
@export var glow_scale: float = 2.2
@export_range(0.0, 1.0) var glow_alpha: float = 0.7

@export_group("Phrase")
## The local player's phrase bubble stays this long (opponents use their seat's `bubble_sec`).
@export var say_sec: float = 2.0
## Gap between the tail tip and the plate.
@export var say_gap: float = 6.0
## The bubble keeps this far from the screen edges.
@export var say_edge: float = 6.0
## The tail stands at this share of the bubble's width (the plate is at the left: the bubble leans right).
@export_range(0.0, 1.0) var say_tail_x: float = 0.25

@export_group("Throw")
## Size of the thing in flight, px.
@export var throw_px: float = 72.0
## Flight time from the author to the target.
@export var throw_sec: float = 0.7
## Arc height and the size at its top (× `throw_px`).
@export var throw_arc_px: float = 120.0
@export var throw_apex_scale: float = 1.35
## Share of the flight where the eye sees contact: the hit sounds and the target flinches here.
@export_range(0.5, 1.0) var throw_touch_at: float = 0.8
## Stamp on the target: pops in (`stamp_from` → `stamp_peak` → 1, the peak at `stamp_peak_at` of
## `stamp_pop_sec`), stays, fades; tilted up to `stamp_tilt_deg`.
@export var stamp_from: float = 0.4
@export var stamp_peak: float = 1.1
@export_range(0.1, 0.9) var stamp_peak_at: float = 0.6
@export var stamp_pop_sec: float = 0.15
@export var stamp_hold_sec: float = 1.0
@export var stamp_fade_sec: float = 0.4
@export var stamp_tilt_deg: float = 15.0
## Bits of the hit: size (px, ± `bit_size_jitter`) and life.
@export var bit_px: float = 26.0
@export_range(0.0, 0.9) var bit_size_jitter: float = 0.3
@export var bits_sec: float = 0.6
## Bits leave evenly around, each turned up to this share of its slice.
@export_range(0.0, 0.5) var bit_angle_jitter: float = 0.3
## How far a bit goes, × the throw's `particle_spread`.
@export var bit_reach_min: float = 0.7
@export var bit_reach_max: float = 1.1
## Spin of a bit over its life, up to ± this many radians.
@export var bit_spin: float = 3.0
## The target flinches this far when hit.
@export var hit_shake_px: float = 6.0
## The piece that jumps off a hit (`ThrowLook.topping`): time, way aside, height and fall (× the target's side), turns.
@export var hop_sec: float = 1.0
@export var hop_reach: float = 0.75
@export var hop_lift: float = 0.55
@export var hop_fall: float = 0.9
@export var hop_turns: float = 1.2
