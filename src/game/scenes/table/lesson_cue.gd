class_name LessonCue
extends Control

## Masha's words over the cloth in the first mission. A single phrase is a speech bubble under her
## nameplate, its tail up to her. While she explains something new (several steps), the phrases pop one
## after another, each by what it is about, and stay: under the packet, over the hand, over the ranks,
## the last one small beside her portrait. The table dims and a soft light slides to the newest one's
## thing; with the last phrase it is bright again.
## It never takes input: the player may move at any moment. The look is in the scene.

## The next phrase has come by itself (the first one and `settle` do not report).
signal ev_step

@export_group("Nodes")
@export var dim: ColorRect
## Under her nameplate.
@export var plate: HintCloud
## By the things on the table.
@export var packet_cloud: HintCloud
@export var hand_cloud: HintCloud
@export var picker_cloud: HintCloud
## Small, beside her portrait.
@export var aside_cloud: HintCloud
@export_group("Place")
## The bubble stands this far under the rail's top middle (design pixels of the seats' scale).
@export var under_rail: float = 38.0
## A long line shrinks to keep this far from the screen's sides.
@export var side_gap: float = 12.0
## Free space between the tip of a tail and its thing.
@export var tip_gap: float = 6.0
## Landscape, and the packet's cloud where there is no room under it: the clouds of the packet and of
## the ranks stand beside them, at this height of them.
@export_range(0.0, 1.0) var beside_height: float = 0.5
## The small cloud's tail comes to this height of her portrait.
@export_range(0.0, 1.0) var aside_height: float = 0.5
@export_group("Pace")
## A phrase stays this long…
@export var phrase_sec: float = 0.9
## …and this much longer for each of its letters.
@export var letter_sec: float = 0.05
@export_group("Light")
## The table dims, brightens and the light moves within this time.
@export var light_sec: float = 0.55
## Radius of a spot: the half diagonal of what it shows, times this.
@export var spot_span: float = 1.9
## The same for the speaker's portrait: wide enough for the words over her head.
@export var speaker_span: float = 2.3

## Places of the phrases (`at` of a step).
const PACKET := "packet"
const HAND := "hand"
const PICKER := "picker"
const ASIDE := "aside"
const SPEAKER := "speaker"

var _steps: Array = []
var _index: int = 0
## Place → its cloud, "" = under her nameplate; the clouds with a phrase on them now.
var _clouds: Dictionary = {}
var _said: Dictionary = {}
## What the player has already dealt with in this move: its phrases are not needed any more.
var _done: Array[String] = []
## Places whose cloud stands beside its thing on this screen.
var _beside: Array[String] = []
var _apex := Vector2.ZERO
var _pace: Tween
var _light: Tween
var _dimmed: bool = false
## Target and current holes of the dimmer: x, y, radius.
var _spot := Vector3.ZERO
var _speaker := Vector3.ZERO
var _spot_now := Vector3.ZERO
var _speaker_now := Vector3.ZERO


func _ready() -> void:
	_clouds = {"": plate, PACKET: packet_cloud, HAND: hand_cloud, PICKER: picker_cloud, ASIDE: aside_cloud}
	plate.resized.connect(_place)
	dim.resized.connect(_fit_dim)
	_fit_dim()
	_set_holes(1.0, Vector3.ZERO, Vector3.ZERO)
	dim.modulate.a = 0.0
	hide()


## Phrases in a row, each `{"text", "light", "at"}`: `light` names what it is about, "" = the whole
## table; `at` = its place: "packet", "hand", "picker", "aside", "" = under her nameplate. A line break
## in a phrase of the packet or the ranks works only beside them.
## They stay until the next call; [] takes everything away.
func tell(steps: Array) -> void:
	if steps == _steps:
		return
	_steps = steps.duplicate(true)
	_index = 0
	_done = []
	_stop(_pace)
	for at: String in _said.keys():
		_hush(at)
	if _steps.is_empty():
		_brighten()
	else:
		_say()


## The player has begun a move and dealt with these things (`light` of the steps): the words over them
## leave, the next phrase is about what is still to do.
func settle(done: Array[String]) -> void:
	if _steps.is_empty() or done == _done:
		return
	_done = done
	for at in done:
		_hush(at)
	var next := _ahead(_index)
	if next != _index:
		_index = next
		_say()


## The newest phrase, {} without one.
func current() -> Dictionary:
	return _steps[_index] if _index < _steps.size() else {}


## What the phrase is about, "" = the whole table.
func light() -> String:
	return str(current().get("light", ""))


## Lights `spot` and the speaker (global rects) while the phrase is about something.
func light_up(spot: Rect2, speaker: Rect2) -> void:
	if light().is_empty() or not spot.has_area():
		_brighten()
		return
	var to := _hole(spot, spot_span)
	var face := _hole(speaker, speaker_span) if speaker.has_area() else Vector3.ZERO
	if _dimmed and to.is_equal_approx(_spot) and face.is_equal_approx(_speaker):
		return
	_spot = to
	_speaker = face
	# The first light opens in its place, the next ones slide over.
	var from := _spot_now if _dimmed else Vector3(to.x, to.y, 0.0)
	var from_face := _speaker_now if _dimmed else Vector3(face.x, face.y, 0.0)
	_dimmed = true
	show()
	_stop(_light)
	_light = create_tween().set_parallel().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_light.tween_property(dim, "modulate:a", 1.0, light_sec)
	_light.tween_method(_set_holes.bind(from, from_face), 0.0, 1.0, light_sec)


## `rail` = the rail's top middle on screen, `k` = the scale of the seats.
func place_at(rail: Vector2, k: float) -> void:
	_apex = rail + Vector2.DOWN * under_rail * k
	_place()


## Where the things are on screen (global rects): the packet, the hand, the ranks and the speaker's
## portrait; `floor_y` = the lowest edge of what lies over the hand. `wide` = a landscape screen;
## `right` = its usable edge.
func place(spots: Dictionary, floor_y: float, wide: bool, right: float) -> void:
	var packet: Rect2 = spots.get(PACKET, Rect2())
	var hand: Rect2 = spots.get(HAND, Rect2())
	var line := hand_cloud.size.y + hand_cloud.tail_length + tip_gap
	_beside.clear()
	if wide:
		_beside.append(PICKER)
	if wide or hand.position.y - packet.end.y < line * 2.0:
		_beside.append(PACKET)
	var end := right - global_position.x - side_gap
	var low := floor_y - global_position.y
	for at: String in [PACKET, PICKER, ASIDE, HAND]:
		var spot: Rect2 = spots.get(SPEAKER if at == ASIDE else at, Rect2())
		if not _said.has(at) or not spot.has_area():
			continue
		spot.position -= global_position
		var cloud: HintCloud = _clouds[at]
		if at == HAND:
			cloud.stand_over_hand(spot, low, tip_gap, side_gap, end)
		elif at == ASIDE:
			cloud.stand_beside(spot, aside_height, tip_gap, side_gap, end)
		elif at in _beside:
			cloud.stand_beside(spot, beside_height, tip_gap, side_gap, end)
		elif at == PACKET:
			cloud.stand_under(spot, tip_gap, side_gap, end)
			low = maxf(low, cloud.position.y + cloud.size.y)
		else:
			cloud.stand_over(spot, tip_gap, side_gap, end)


## Lower edge of the bubble under her nameplate on screen, 0 without one.
func bottom() -> float:
	return global_position.y + plate.position.y + plate.size.y if _said.has("") else 0.0


func _say() -> void:
	var at := str(current().get("at", ""))
	var text := str(current()["text"])
	if at in [PACKET, PICKER] and not at in _beside:
		text = text.replace("\n", " ")
	_said[at] = true
	show()
	(_clouds[at] as HintCloud).say(text)
	_stop(_pace)
	if _index < _steps.size() - 1:
		_pace = create_tween()
		_pace.tween_interval(phrase_sec + text.length() * letter_sec)
		_pace.tween_callback(_next)


func _next() -> void:
	_index = _ahead(_index + 1)
	_say()
	ev_step.emit()


## The first step from this one on that is still of use; the last one always is.
func _ahead(from: int) -> int:
	for i in range(from, _steps.size() - 1):
		if not str(_steps[i].get("light", "")) in _done:
			return i
	return _steps.size() - 1


func _hush(at: String) -> void:
	if _said.erase(at):
		(_clouds[at] as HintCloud).fade()


func _brighten() -> void:
	if _dimmed:
		_dimmed = false
		_stop(_light)
		_light = create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
		_light.tween_property(dim, "modulate:a", 0.0, light_sec)


func _hole(rect: Rect2, span: float) -> Vector3:
	var to_local := dim.get_global_transform().affine_inverse()
	var at := to_local * rect.get_center()
	return Vector3(at.x, at.y, rect.size.length() * 0.5 * to_local.get_scale().x * span)


func _set_holes(t: float, from: Vector3, from_face: Vector3) -> void:
	_spot_now = from.lerp(_spot, t)
	_speaker_now = from_face.lerp(_speaker, t)
	var look := dim.material as ShaderMaterial
	look.set_shader_parameter("hole_a", _spot_now)
	look.set_shader_parameter("hole_b", _speaker_now)


func _fit_dim() -> void:
	(dim.material as ShaderMaterial).set_shader_parameter("rect_size", dim.size)


func _place() -> void:
	plate.fit = minf(1.0, (size.x - side_gap * 2.0) / maxf(1.0, plate.size.x))
	plate.position = _apex - global_position - plate.size * 0.5


static func _stop(tween: Tween) -> void:
	if tween != null and tween.is_valid():
		tween.kill()
