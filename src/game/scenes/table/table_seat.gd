class_name TableSeat
extends Button

const PenaltyLight = preload("res://src/game/scenes/table/penalty_light.gd")

## An opponent of the noir table: an arched portrait over a plate with the name, a small face-down
## stack of the cards in hand with its count. Whoever acts wears a glowing gold arch
## that melts clockwise as the turn time runs out (`TurnGlow`); the author of the last packet shouts the
## claimed rank in a bubble («Короли!»), no rim. Minuses are a red disc on the portrait. During table
## animations the counts follow the flying cards (`add_cards`, `add_minus`).

signal ev_seat_pressed(seat: int)
## The bubble was shown, replaced, hidden or resized: the table re-checks the lanes of all bubbles.
signal ev_bubble_changed

@export var portrait: Portrait
## Penalty light behind the portrait: a pile taken by this player (`PenaltyLight`); empty = none.
@export var penalty_light: PenaltyLight
@export var plate: PanelContainer
@export var name_label: Label
@export var info_label: Label
@export var minus_badge: Control
@export var minus_label: Label
@export var hand_stack: CardStack
@export var status_label: Label
## Turn timer of the acting player: the glowing arch melts clockwise from its top.
@export var turn_glow: TurnGlow
## Claim and reaction bubble over the portrait; its tail points down at the portrait.
@export var bubble: SpeechBubble
## Portrait + plate; the space above it holds the bubble.
@export var box: Control
@export var bubble_sec: float = 2.0
## A bubble keeps this far from the screen edges.
@export var bubble_edge: float = 6.0
## The bubble stands this far right of the portrait's middle (the mock's «Короли!»), its tail at
## `bubble_tail_x` of its width.
@export var bubble_shift: float = 30.0
@export_range(0.0, 1.0) var bubble_tail_x: float = 0.44
## Draw order of the bubble: a reaction stands over the neighbours' claim bubbles while it shows.
@export var bubble_z: int = 5
@export var reaction_z: int = 7
## Dimming of a player out of the deal.
@export var gone_tint: Color = Color(0.55, 0.55, 0.58)
## Portrait height / seat width.
@export var head_ratio: float = 1.1
@export_group("Exit from the deal")
## The warm glint of a confirmed exit: a short soft rise, then the portrait melts into `gone_tint`.
@export var exit_glint: Color = Color(1.28, 1.16, 0.96)
@export var exit_glint_sec: float = 0.1
@export var exit_fade_sec: float = 0.4
## Plain exit mark; with `exit_glyph` the check sign leads it when the font has that glyph.
@export var exit_word: String = "вышел"
@export var exit_glyph: String = "✓"

var seat: int = -1
var _bubble_token: int = 0
var _cards: int = 0
var _count_tween: Tween
var _minus: int = 0
var _gone_text: String = ""
var _say: String = ""
## The table hid this bubble so it does not cover a claim (`apply_lane`); it comes back on its own.
var _lane_hidden: bool = false
## Reserve the reaction's space through its fade so the claim cannot jump over it.
var _ending: bool = false
## The tail's x in the bubble at its own place, before a lane moved it.
var _tail_base_x: float = 0.0
## Arch top to plate bottom, set by the club room layout; < 0 = the portrait follows the width.
var _body: float = -1.0
## The seat shows a confirmed exit (set by `setup` and `show_out`, cleared by `clear_out`).
var _exited: bool = false
var _exit_tween: Tween
var _status_look: StringName = &""


func _ready() -> void:
	pressed.connect(func() -> void: ev_seat_pressed.emit(seat))
	item_rect_changed.connect(_fit)
	bubble.visibility_changed.connect(func() -> void:
		if _ending and not bubble.visible:
			_ending = false
			ev_bubble_changed.emit())
	_status_look = status_label.theme_type_variation
	bubble.hide()
	_fit()


## `info` = the seat dictionary of the view; `turn_ratio` < 0 hides the timer.
func setup(info: Dictionary, title: String, is_actor: bool, is_target: bool, turn_ratio: float) -> void:
	seat = int(info.get("seat", -1))
	portrait.portrait_id = int(info.get("avatar", 0))
	var alive := bool(info.get("alive", true))
	# Surrendered mid-deal: out of the tournament, but a bot still plays the cards out.
	var surrendered := not alive and int(info.get("cards", 0)) > 0
	var gone := bool(info.get("out", false)) or (not alive and not surrendered)
	# Only a confirmed exit of a living player wears the exit mark; surrender and elimination keep their words.
	var exited := bool(info.get("out", false)) and alive
	# The confirmed view may arrive in the very frame show_out starts the glint.
	# Keep that tween alive on repeat renders, but reset it when the deal changes.
	if not (exited and _exited and _exit_tween != null and _exit_tween.is_running()):
		_stop_exit_tween()
		portrait.modulate = gone_tint if exited else Color.WHITE
	box.modulate = gone_tint if gone and not exited else Color.WHITE
	name_label.text = title
	var minus: Array = info.get("minus", [])
	_gone_text = ""
	if surrendered:
		_gone_text = "сдался"
	elif not alive:
		_gone_text = "выбыл"
	elif bool(info.get("out", false)):
		_gone_text = "вышел"
	var status := ""
	if bool(info.get("left", false)):
		status = "ушёл · бот"
	elif bool(info.get("away", false)):
		status = "отошёл"
	elif not bool(info.get("connected", true)):
		status = "нет связи"
	if not _gone_text.is_empty():
		status = _gone_text
	status_label.text = status
	status_label.visible = not status.is_empty()
	show_counts(int(info.get("cards", 0)), minus.size())
	_set_exited(exited and not surrendered)
	# The actor's arch is the gold timer glow. The claim's author has no mark: the bubble says it.
	plate.theme_type_variation = &"NoirSeatPlateOn" if is_actor else &"NoirSeatPlate"
	var timed := is_actor and turn_ratio >= 0.0
	turn_glow.visible = is_actor
	z_index = 1 if is_actor else 0
	set_turn_ratio(turn_ratio if timed else (1.0 if is_actor else 0.0))
	if is_actor:
		turn_glow.start_pulse()
	else:
		turn_glow.stop_pulse()
	_fit()


func set_turn_ratio(ratio: float) -> void:
	var value := clampf(ratio, 0.0, 1.0)
	turn_glow.ratio = value


## The claim of the last packet said aloud over the portrait («Короли!»); empty hides it.
func set_say(line: String) -> void:
	_say = line
	if _bubble_token == 0 or (not bubble.visible and not _lane_hidden):
		_show_bubble(_say, null)


## A reaction phrase pops out of the portrait for `bubble_sec`, standing in for the claim; then the
## claim comes back, or the bubble fades away.
func show_reaction(line: String, picture: Texture2D) -> void:
	_bubble_token += 1
	if not _show_bubble(line, picture, &"NoirSeatReaction"):
		return
	bubble.z_index = reaction_z
	bubble.pop_in()
	var token := _bubble_token
	get_tree().create_timer(bubble_sec).timeout.connect(func() -> void:
		if token == _bubble_token and is_instance_valid(bubble):
			_bubble_token = 0
			bubble.z_index = bubble_z
			if _say.is_empty():
				_ending = bubble.visible
				_lane_hidden = false
				bubble.fade_out()
			else:
				_show_bubble(_say, null)
	)


func center_global() -> Vector2:
	return portrait.global_position + portrait.size * 0.5


## The portrait on screen: reactions pop over it, throws hit it.
func portrait_rect_global() -> Rect2:
	return portrait.get_global_rect()


## A soft brightening of the card count (text and colours untouched) for `sec`, e.g. at the last cards.
func glow_count(sec: float, peak: float = 1.3) -> void:
	_stop_count_glow()
	_count_tween = create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_count_tween.tween_property(info_label, "self_modulate", Color(peak, peak, peak), sec * 0.45)
	_count_tween.tween_property(info_label, "self_modulate", Color.WHITE, sec * 0.55)


func _stop_count_glow() -> void:
	if _count_tween != null:
		_count_tween.kill()
		_count_tween = null
	info_label.self_modulate = Color.WHITE


func show_counts(cards: int, minus: int) -> void:
	_stop_count_glow()
	_cards = maxi(0, cards)
	_minus = maxi(0, minus)
	hand_stack.count = _cards
	info_label.text = str(_cards)
	minus_badge.visible = _minus > 0
	minus_label.text = "−%d" % _minus


## A card leaves (negative) or lands on the hand stack.
func add_cards(delta: int) -> void:
	show_counts(_cards + delta, _minus)
	if delta > 0:
		hand_stack.bump()


func add_minus(delta: int = 1) -> void:
	show_counts(_cards, _minus + delta)


func cards_shown() -> int:
	return _cards


func minus_shown() -> int:
	return _minus


## The player has just left the deal (confirmed by an `out` event): a short warm glint, the portrait
## melts into the muted tint over `exit_fade_sec`, the plate swaps the dim zero for the exit mark.
## Once per exit: a seat that already shows it stays as it is.
func show_out() -> void:
	if _exited:
		return
	_stop_exit_tween()
	_gone_text = exit_word
	_set_exited(true)
	_exit_tween = create_tween()
	_exit_tween.tween_property(portrait, "modulate", exit_glint, exit_glint_sec).from(Color.WHITE).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	_exit_tween.tween_property(portrait, "modulate", gone_tint, exit_fade_sec).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)


## Back to a live seat for a new deal: no tint, no exit mark, the count is back.
func clear_out() -> void:
	_stop_exit_tween()
	_gone_text = ""
	portrait.modulate = Color.WHITE
	box.modulate = Color.WHITE
	status_label.visible = false
	_set_exited(false)


func exit_shown() -> bool:
	return _exited


## The exit mark of this font: «✓ вышел» when the font has the check sign, else just «вышел».
func exit_text() -> String:
	var font := status_label.get_theme_font(&"font")
	if not exit_glyph.is_empty() and font != null and font.has_char(exit_glyph.unicode_at(0)):
		return "%s %s" % [exit_glyph, exit_word]
	return exit_word


func _set_exited(on: bool) -> void:
	_exited = on
	# The count row (stack, icon, number) steps aside: the mark replaces the dim zero.
	info_label.get_parent().visible = not on
	if on:
		status_label.theme_type_variation = &"NoirSeatExit"
		status_label.text = exit_text()
		status_label.visible = true
	else:
		status_label.theme_type_variation = _status_look


func _stop_exit_tween() -> void:
	if _exit_tween != null:
		_exit_tween.kill()
		_exit_tween = null


## Departures leave from the top card.
func stack_rect() -> Rect2:
	return hand_stack.top_rect_global()


func landing_rect() -> Rect2:
	return hand_stack.next_rect_global()


func _show_bubble(line: String, picture: Texture2D, look: StringName = &"NoirBubbleLabel") -> bool:
	_lane_hidden = false
	_ending = false
	var shown := bubble.show_line(line, picture, look)
	if shown:
		bubble.position = Vector2(_bubble_x(), 0.0)
		_place_tail()
	ev_bubble_changed.emit()
	return shown


## The bubble as the table's lane resolver (`BubbleLanes`) sees it, at its own place; empty = none up.
## Always measure from the original position so offsets never accumulate.
func lane_info() -> Dictionary:
	if not (bubble.visible or _lane_hidden):
		return {}
	var body := Rect2(global_position + Vector2(_bubble_x(), 0.0), bubble.size)
	var face := portrait.get_global_rect()
	return {
		"body": body,
		"limits": Vector2(bubble_edge, get_viewport_rect().size.x - bubble_edge),
		"tip": Vector2(body.position.x + _tail_base_x, body.end.y + bubble.tail_length),
		"inset": bubble.tail_inset,
		"span": Vector2(face.position.x, face.end.x),
		"grade": _bubble_token == 0 and not _ending,
	}


## Paired bubbles keep short tails. Only extra reactions need a longer pointer.
func apply_lane(lane: Dictionary) -> void:
	var away: bool = lane["hidden"]
	var was_away := _lane_hidden
	_lane_hidden = away
	if away:
		bubble.hide()
		return
	if was_away:
		bubble.show()
	bubble.position = Vector2(_bubble_x() + float(lane.get("dx", 0.0)), lane["dy"])
	bubble.set_tail_x(float(lane["tail_x"]) - global_position.x - bubble.position.x)
	bubble.tail.scale.y = 1.0 + float(lane.get("extension", 0.0)) / maxf(1.0, bubble.tail_length)


## Portrait + plate height (no bubble room) of this seat at `width`.
func visible_height(width: float) -> float:
	return _head_height(width) + float(box.get_theme_constant("separation")) + plate.get_combined_minimum_size().y


## Club room: the seat is `height` tall from the arch top to the plate bottom, whatever its width;
## < 0 gives the portrait back to the width (`head_ratio`).
func set_body_height(height: float) -> void:
	if is_equal_approx(height, _body):
		return
	_body = height
	_fit()


func _head_height(width: float) -> float:
	if _body > 0.0:
		return maxf(0.0, roundf(_body - float(box.get_theme_constant("separation")) - plate.get_combined_minimum_size().y))
	return roundf(width * head_ratio)


## Head height follows the width (or the club room's seat height).
func _fit() -> void:
	if box == null:
		return
	var head := box.get_node("Head") as Control
	head.custom_minimum_size.y = _head_height(size.x)
	if bubble.visible or _lane_hidden:
		bubble.position.x = _bubble_x()
		_place_tail()
		ev_bubble_changed.emit()


## The tail hangs from the bubble's bottom edge, under its text.
func _place_tail() -> void:
	var x := bubble.size.x * bubble_tail_x
	var inset := minf(0.25 * size.x, 28.0)
	bubble.set_tail_x(clampf(x, inset - bubble.position.x, size.x - inset - bubble.position.x))
	bubble.tail.scale.y = 1.0
	_tail_base_x = bubble.tail.position.x


## Claims lean right as in the mock. Reactions lean outwards to leave room for the central claim.
func _bubble_x() -> float:
	var x := (size.x - bubble.size.x) * 0.5 + bubble_shift
	if not is_inside_tree():
		return x
	var screen := get_viewport_rect().size.x
	if (_bubble_token > 0 or _ending) and global_position.x + size.x * 0.5 < screen * 0.5:
		x -= 2.0 * bubble_shift
	var left := global_position.x + x
	var room := maxf(bubble_edge, screen - bubble_edge - bubble.size.x)
	return x + clampf(left, bubble_edge, room) - left
