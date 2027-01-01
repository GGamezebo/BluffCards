extends VBoxContainer

## The player's own numbers in their row of the result (`result.personalStats`, public quick games):
## bluffs passed unchecked, lies caught by choice, the biggest pile given to an opponent. Empty
## counters take no space; a tap or focus explains an icon in a couple of words.

@export var counters: Array[Button]
@export var hint: ResultHint
@export var hide_timer: Timer

const KEYS := ["passedBluffs", "catches", "maxPile"]
const HINTS := ["Блеф без проверки", "Раскрытый блеф · по выбору", "Макс. стопка сопернику"]


func _ready() -> void:
	hide_timer.timeout.connect(hint.hide)
	for i in counters.size():
		var button := counters[i]
		button.focus_entered.connect(_on_focus.bind(i))
		button.pressed.connect(_explain.bind(i))
		button.focus_exited.connect(hint.hide)


## A mouse needs no click: the words come over the icon.
func explain_on_hover(on: bool) -> void:
	for i in counters.size():
		counters[i].tooltip_text = tr(HINTS[i]) if on else ""


func setup(stats: Dictionary) -> void:
	visible = false
	hint.hide()
	for i in counters.size():
		var value := int(stats.get(KEYS[i], 0))
		var button := counters[i]
		button.visible = value > 0
		if button.visible:
			button.get_node("Divider").visible = visible  # only between two shown counters
			visible = true
			button.get_node("Pair/Count").text = str(value)
			button.accessibility_name = "%s · %d" % [tr(HINTS[i]), value]


## Only focus moved by keys explains by itself: a finger put down may be the start of a swipe.
func _on_focus(index: int) -> void:
	if counters[index].has_focus(true):
		_explain(index)


func _explain(index: int) -> void:
	hint.text = tr(HINTS[index])
	hint.present(counters[index])
	hide_timer.start()
