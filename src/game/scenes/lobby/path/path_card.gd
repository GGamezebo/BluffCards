class_name PathCard
extends PathRow

## A level with prizes: a card beside the mark. One prize = its picture, name and sign; several = up to three pictures
## side by side and the count of the rest. The line at the bottom says how near the level is, or that the player stands
## here. Heights of the card are those of its drawn frames (`frames`).

@export var frame: TextureRect
## Height of the card, px of the approved mock → its frame.
@export var frames: Dictionary[int, Texture2D] = {}
@export var glow: Control
## Height of one prize with and without the word of its kind, of several, and of the line at the bottom (mock px).
@export var tall_captioned: int = 145
@export var tall_plain: int = 105
@export var tall_several: int = 225
@export var tall_line: int = 46
## Design px per px of the mock.
@export var mock_scale: float = 0.77088
## Air over and under a card, px.
@export var gap: float = 10.0
## Smallest height of the touched area, px.
@export var touch: float = 88.0
@export_group("One prize")
@export var single: Control
@export var picture: TextureRect
## Height of the picture without a caption, px: a medal reaches over the edges of its small card.
@export var plain_picture: float = 101.0
@export var picture_glow: CanvasItem
@export var words: Control
@export var caption: Label
@export var title: Label
@export var name_looks: Array[StringName] = [&"NoirPathName", &"NoirPathNameMid", &"NoirPathNameLong"]
@export var plain_name_looks: Array[StringName] = [&"NoirPathNameMid", &"NoirPathNameLong"]
@export_group("Several")
@export var several: Control
@export var row: Container
@export var prize_scene: PackedScene
@export var divider_scene: PackedScene
@export var most: int = 3
## «+4»: prizes without a picture here.
@export var rest: Label
@export_group("Both")
@export var status: PathStatus
@export var line: Control
@export var line_label: Label
@export var goal_text: String = "Ещё %s XP"
@export var here_text: String = "Вы здесь"
@export_group("Mark")
@export var number_looks: Array[StringName] = [&"NoirPathMark", &"NoirPathMarkSmall"]
@export var number_room: float = 50.0
## The mark of a small card is a little smaller.
@export var mark: Control
@export var small_mark_scale: float = 0.83


func setup(at: int, prizes: Array, current: bool, left_xp: int) -> void:
	level = at
	number.text = str(at)
	fit(number, number_looks, number_room)
	var first: Dictionary = prizes[0]
	var one := prizes.size() == 1
	var captioned: bool = (first["look"] as RewardLook).names_kind
	var tall := tall_several if not one else tall_captioned if captioned else tall_plain
	var has_line := current or left_xp > 0
	single.visible = one
	several.visible = not one
	var body := tall * mock_scale
	single.size.y = body
	if one:
		_show_one(first, captioned)
	else:
		_show_several(prizes)
	line.visible = has_line
	if has_line:
		tall += tall_line
		line_label.text = here_text if current else tr(goal_text) % Cards.chips(left_xp)
		line_label.theme_type_variation = &"NoirPathHereSmall" if current else &"NoirPathGoal"
	var height := tall * mock_scale
	custom_minimum_size.y = height + gap * 2.0
	size.y = custom_minimum_size.y
	frame.texture = frames[tall]
	var spare := maxf(0.0, touch - height) * 0.5
	button.offset_top = gap - spare
	button.offset_bottom = -gap + spare
	button.accessibility_name = tr("Уровень %d") % at + ": " + ", ".join(prizes.map(func(prize: Dictionary) -> String: return prize["words"]))
	line.position.y = gap + height - line.size.y
	# With the line the picture stays in the middle of the card, the mark nearly so.
	var middle := gap + (height * 0.5 if one else 111.0 * mock_scale)
	status.position.y = (gap + body * 0.5 if one else middle) - status.size.y * 0.5
	mark.position.y = middle - mark.size.y * 0.5
	mark.scale = Vector2.ONE * (small_mark_scale if one and not captioned and not current else 1.0)
	glow.visible = current
	set_current(current)


func mark_y() -> float:
	return mark.position.y + mark.size.y * 0.5


func _show_one(prize: Dictionary, captioned: bool) -> void:
	picture.texture = prize["picture"]
	picture_glow.visible = not captioned
	if not captioned:
		picture.offset_top = -plain_picture * 0.5
		picture.offset_bottom = plain_picture * 0.5
	caption.visible = captioned
	caption.text = tr((prize["look"] as RewardLook).kind_name)
	title.text = prize["words"]
	fit(title, name_looks if captioned else plain_name_looks, title.custom_minimum_size.x, 2)
	status.show_state(prize["state"])


func _show_several(prizes: Array) -> void:
	var states := {}
	for prize: Dictionary in prizes:
		states[prize["state"]] = true
	var same := states.size() == 1
	var shown := mini(prizes.size(), most)
	var cells: Array[PathPrize] = []
	var smallest := 0
	for i in shown:
		if i > 0:
			row.add_child(divider_scene.instantiate())
		var cell := prize_scene.instantiate() as PathPrize
		row.add_child(cell)
		cell.custom_minimum_size.x = (row.size.x - (shown - 1) * 30.0) / shown
		cell.size.x = cell.custom_minimum_size.x
		cell.setup(prizes[i], not same)
		cells.append(cell)
		smallest = maxi(smallest, cell.name_looks.find(cell.title.theme_type_variation))
	for cell in cells: # Names of one level are of one size.
		cell.title.theme_type_variation = cell.name_looks[smallest]
	rest.visible = prizes.size() > shown
	rest.text = "+%d" % (prizes.size() - shown)
	status.visible = same
	if same:
		status.show_state(prizes[0]["state"])
