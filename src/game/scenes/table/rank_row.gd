class_name RankRow
extends Container

## 13 ranks «2 … Т». Strip mode (above the felt): the claim is lit, collected ranks fade, a tap
## asks for the rank info. Picker mode (opening a round): choose the claim; collected ranks are closed.

signal ev_rank_pressed(rank: int)

@export var picker: bool = false
@export var dead_alpha: float = 0.32
## Punch of a rank cell when its four arrives.
@export var pulse_scale: float = 1.45
@export var pulse_sec: float = 0.45

@export_group("Fit")
## Grid layouts `fit` tries (column counts); the one giving the biggest cells wins.
@export var fit_columns: Array[int] = [5, 7, 13]
## Spacer cells shown only at `gap_columns` columns (keeps a short last row off the left edge).
@export var gap_cells: Array[Control] = []
@export var gap_columns: int = 5
## Cells never grow past their design size.
@export var fit_max_scale: float = 1.0
## How far a cell may reach into the `avoid` rect (its outer band) before the layout counts as blocked.
@export var fit_avoid_slack: float = 50.0

var _buttons: Array[Button] = []
var _claim: int = -1
var _group := ButtonGroup.new()


func _ready() -> void:
	for child in get_children():
		var button := child as Button
		if button == null:
			continue
		var rank := _buttons.size()
		_buttons.append(button)
		if picker:
			button.button_group = _group
		button.pressed.connect(_on_pressed.bind(rank))


## `dead`: rank → seat holding that minus. `claim`: lit rank in strip mode / chosen rank in picker mode.
func set_state(dead: Dictionary, claim: int, enabled: bool = true) -> void:
	_claim = claim
	for rank in _buttons.size():
		var button := _buttons[rank]
		var is_dead := dead.has(rank)
		if picker:
			button.disabled = is_dead or not enabled
			button.set_pressed_no_signal(rank == claim and not is_dead)
			if not enabled and button.button_pressed:
				button.add_theme_stylebox_override("disabled", button.get_theme_stylebox("pressed"))
				button.add_theme_color_override("font_disabled_color", button.get_theme_color("font_pressed_color"))
			elif button.has_theme_stylebox_override("disabled"):
				button.remove_theme_stylebox_override("disabled")
				button.remove_theme_color_override("font_disabled_color")
		else:
			button.set_pressed_no_signal(rank == claim)
		button.modulate.a = dead_alpha if is_dead else 1.0


## Only these ranks are in the deck, the others leave the row ([] = all 13).
func show_ranks(ranks: Array) -> void:
	for rank in _buttons.size():
		_buttons[rank].visible = ranks.is_empty() or ranks.has(rank)


func global_center(rank: int) -> Vector2:
	if rank < 0 or rank >= _buttons.size():
		return get_global_rect().get_center()
	return _buttons[rank].get_global_rect().get_center()


## Grid mode: pick the column count and scale that fit `area` (parent-local rect) best; centred
## across, `valign` down (0 top … 1 bottom). A layout whose cells cut into `avoid` deeper than
## `fit_avoid_slack` is skipped while another one stays clear.
func fit(area: Rect2, valign: float = 0.5, avoid: Rect2 = Rect2()) -> void:
	var grid := self as Object as GridContainer
	if grid == null or _buttons.is_empty() or area.size.x <= 0.0 or area.size.y <= 0.0:
		return
	var cell := Vector2.ZERO
	for button in _buttons:
		cell = cell.max(button.get_combined_minimum_size())
	var sep := Vector2(get_theme_constant("h_separation"), get_theme_constant("v_separation"))
	var keep_out := avoid.grow(-fit_avoid_slack)
	var best: Dictionary = {}
	for cols in fit_columns:
		var gaps := cols == gap_columns and _buttons.all(func(button: Button) -> bool: return button.visible)
		var cells := _cells(gaps)
		cols = mini(cols, cells.size())
		var rows := ceili(float(cells.size()) / cols)
		var box := Vector2(cols * cell.x + (cols - 1) * sep.x, rows * cell.y + (rows - 1) * sep.y)
		var k := minf(fit_max_scale, minf(area.size.x / box.x, area.size.y / box.y))
		var at := Vector2(area.get_center().x - box.x * k * 0.5, area.position.y + (area.size.y - box.y * k) * valign)
		var clear := true
		if keep_out.has_area():
			for i in cells.size():
				var spot := Rect2(at + Vector2(i % cols, floori(float(i) / cols)) * (cell + sep) * k, cell * k)
				if cells[i] is Button and spot.intersects(keep_out):
					clear = false
					break
		var better: bool = best.is_empty() or (clear and not best["clear"]) or (clear == best["clear"] and k > best["k"])
		if better:
			best = {"cols": cols, "k": k, "box": box, "at": at, "clear": clear, "gaps": gaps}
	grid.columns = best["cols"]
	for gap in gap_cells:
		gap.visible = best["gaps"]
	size = best["box"]
	scale = Vector2.ONE * best["k"]
	position = best["at"]


## Grid cells in order: the ranks, plus the spacers when they show.
func _cells(gaps: bool) -> Array[Control]:
	var out: Array[Control] = []
	for child in get_children():
		if (child is Button and child.visible) or (gaps and gap_cells.has(child)):
			out.append(child)
	return out


## A rank just collected: its cell punches once.
func pulse(rank: int) -> void:
	if rank < 0 or rank >= _buttons.size():
		return
	var button := _buttons[rank]
	button.pivot_offset = button.size * 0.5
	button.scale = Vector2.ONE * pulse_scale
	button.create_tween().tween_property(button, "scale", Vector2.ONE, pulse_sec).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func _on_pressed(rank: int) -> void:
	if not picker:
		_buttons[rank].set_pressed_no_signal(rank == _claim)
	ev_rank_pressed.emit(rank)
