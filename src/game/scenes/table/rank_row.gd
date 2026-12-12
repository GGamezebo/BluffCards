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
func set_state(dead: Dictionary, claim: int) -> void:
	_claim = claim
	for rank in _buttons.size():
		var button := _buttons[rank]
		var is_dead := dead.has(rank)
		if picker:
			button.disabled = is_dead
			button.set_pressed_no_signal(rank == claim and not is_dead)
		else:
			button.set_pressed_no_signal(rank == claim)
		button.modulate.a = dead_alpha if is_dead else 1.0


func global_center(rank: int) -> Vector2:
	if rank < 0 or rank >= _buttons.size():
		return get_global_rect().get_center()
	return _buttons[rank].get_global_rect().get_center()


## Grid mode: pick the column count and scale that fit `area` (parent-local rect) best,
## and centre the grid in it.
func fit(area: Rect2) -> void:
	var grid := self as Object as GridContainer
	if grid == null or _buttons.is_empty() or area.size.x <= 0.0 or area.size.y <= 0.0:
		return
	var cell := Vector2.ZERO
	for button in _buttons:
		cell = cell.max(button.get_combined_minimum_size())
	var sep := Vector2(get_theme_constant("h_separation"), get_theme_constant("v_separation"))
	var best_cols := grid.columns
	var best_scale := -1.0
	var best_size := Vector2.ZERO
	for cols in fit_columns:
		var cells := _buttons.size() + (gap_cells.size() if cols == gap_columns else 0)
		var rows := ceili(float(cells) / cols)
		var box := Vector2(cols * cell.x + (cols - 1) * sep.x, rows * cell.y + (rows - 1) * sep.y)
		var k := minf(fit_max_scale, minf(area.size.x / box.x, area.size.y / box.y))
		if k > best_scale:
			best_cols = cols
			best_scale = k
			best_size = box
	grid.columns = best_cols
	for gap in gap_cells:
		gap.visible = best_cols == gap_columns
	size = best_size
	scale = Vector2.ONE * best_scale
	position = area.get_center() - best_size * best_scale * 0.5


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
