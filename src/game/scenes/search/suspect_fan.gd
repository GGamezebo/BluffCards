class_name SuspectFan
extends Control

## «Подбираем соперников…» art: a fan of ornate cards before an art-deco night city. Side cards are the
## seats: joined players flip to their portraits, free seats stay strangers' silhouettes. Under the gold
## loupe the gold card keeps changing suspects while the search runs. Visual only: the server picks.

## Card `index` of the opening fan leaves the centre (the gold one is the last).
signal ev_card_dealt(index: int)
## A side card turns over: an opponent sat down.
signal ev_player_found

## Fan art drawn at `stage_size`; scaled to the free space, centred.
@export var stage: Control
@export var stage_size := Vector2(720, 480)
@export var stage_scale_max: float = 1.45
@export var side_cards: Array[SuspectCard] = []
@export var centre_card: SuspectCard
## Loupe art inside a fixed anchor node; it sways around its place there.
@export var loupe: Control
@export var rays: Control
## Two halves of the city's lit windows; they breathe out of phase.
@export var lights: Array[CanvasItem] = []
## Twinkling stars around the loupe.
@export var sparkles: Array[Control] = []
## Seconds between two suspects under the loupe.
@export var flip_sec: float = 1.4
## Centre card scale, its float (px) and seconds per float cycle.
@export var centre_scale: float = 1.12
@export var centre_float: float = 6.0
@export var centre_float_sec: float = 2.6
## Rays turn, degrees per second.
@export var rays_speed: float = 4.0
## Loupe sway: radius in px and seconds per round.
@export var loupe_sway: float = 9.0
@export var loupe_round_sec: float = 3.4
## Window lights: alpha range and seconds per breath.
@export var lights_min: float = 0.45
@export var lights_sec: float = 2.2
## Opening deal: seconds per card and the delay between cards.
@export var deal_sec: float = 0.55
@export var deal_stagger: float = 0.08
## Sparkle: seconds per twinkle and the pause range between twinkles.
@export var sparkle_sec: float = 0.9
@export var sparkle_pause := Vector2(0.4, 1.8)

var _rng := RandomNumberGenerator.new()
var _flip_time: float = 0.0
var _time: float = 0.0
var _loupe_home := Vector2.ZERO
var _centre_home := Vector2.ZERO
var _dealt := false
var _figure := 0
var _known: Array = []


func _ready() -> void:
	_rng.randomize()
	centre_card.scale = Vector2.ONE * centre_scale
	_loupe_home = loupe.position
	resized.connect(_fit_stage)
	_fit_stage()
	for i in side_cards.size():
		side_cards[i].show_stranger(i + 1)
	centre_card.show_stranger(_figure)
	for star in sparkles:
		star.pivot_offset_ratio = Vector2(0.5, 0.5)
		star.scale = Vector2.ZERO
		_twinkle(star)
	_deal.call_deferred()


## Portraits of the players already at the table (without me); the rest of the side cards stay strangers.
func set_players(portrait_ids: Array) -> void:
	for i in side_cards.size():
		var was_known := i < _known.size()
		if i < portrait_ids.size():
			side_cards[i].show_player(int(portrait_ids[i]), _dealt and not was_known)
			if _dealt and not was_known:
				ev_player_found.emit()
		else:
			side_cards[i].show_stranger(i + 1, _dealt and was_known)
	_known = portrait_ids.duplicate()


func _process(delta: float) -> void:
	_time += delta
	rays.rotation_degrees = fmod(rays.rotation_degrees + rays_speed * delta, 360.0)
	var angle := TAU * _time / maxf(loupe_round_sec, 0.1)
	loupe.position = _loupe_home + Vector2(cos(angle), sin(angle) * 0.6) * loupe_sway
	var breath := 0.5 + 0.5 * sin(TAU * _time / maxf(lights_sec, 0.1))
	for i in lights.size():
		var phase := breath if i % 2 == 0 else 1.0 - breath
		lights[i].modulate.a = lerpf(lights_min, 1.0, phase)
	if _dealt:
		centre_card.position.y = _centre_home.y + sin(TAU * _time / maxf(centre_float_sec, 0.1)) * centre_float
		_flip_time += delta
		if _flip_time >= flip_sec:
			_flip_time = 0.0
			_figure += 1
			centre_card.swap_figure(_figure)


## Cards fly out of the centre into the fan, the gold one last.
func _deal() -> void:
	var cards: Array[SuspectCard] = side_cards.duplicate()
	cards.append(centre_card)
	var origin := centre_card.position
	var tween := create_tween().set_parallel().set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	for i in cards.size():
		var card := cards[i]
		var target_pos := card.position
		var target_rot := card.rotation
		card.position = origin + Vector2(0, 60)
		card.rotation = 0.0
		card.modulate.a = 0.0
		var delay := i * deal_stagger
		tween.tween_property(card, "position", target_pos, deal_sec).set_delay(delay)
		tween.tween_property(card, "rotation", target_rot, deal_sec).set_delay(delay)
		tween.tween_property(card, "modulate:a", 1.0, deal_sec * 0.5).set_delay(delay)
		tween.tween_callback(func() -> void: ev_card_dealt.emit(i)).set_delay(delay)
	_centre_home = origin
	tween.chain().tween_callback(func() -> void: _dealt = true)


func _twinkle(star: Control) -> void:
	var tween := star.create_tween()
	tween.tween_interval(_rng.randf_range(sparkle_pause.x, sparkle_pause.y))
	tween.tween_property(star, "scale", Vector2.ONE, sparkle_sec * 0.5).set_trans(Tween.TRANS_SINE)
	tween.parallel().tween_property(star, "rotation", star.rotation + PI * 0.25, sparkle_sec)
	tween.tween_property(star, "scale", Vector2.ZERO, sparkle_sec * 0.5).set_trans(Tween.TRANS_SINE)
	tween.tween_callback(_twinkle.bind(star))


func _fit_stage() -> void:
	var fit := minf(size.x / stage_size.x, size.y / stage_size.y)
	stage.scale = Vector2.ONE * clampf(fit, 0.5, stage_scale_max)
