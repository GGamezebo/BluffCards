class_name TableHints
extends RefCounted

## Which first-time hint fits the table now. Each hint is shown once per device: the ids already
## shown are kept in a small ConfigFile (`path`), so the game explains itself during the first
## deals without a lesson. Presentation only: the view is read, never changed.

const SECTION := "seen"

var _path: String
var _seen: Dictionary = {}


func _init(path: String) -> void:
	_path = path
	var file := ConfigFile.new()
	if not _path.is_empty() and file.load(_path) == OK and file.has_section(SECTION):
		for id in file.get_section_keys(SECTION):
			_seen[id] = true


func is_seen(id: String) -> bool:
	return _seen.has(id)


func mark_seen(id: String) -> void:
	if id.is_empty() or _seen.has(id):
		return
	_seen[id] = true
	if _path.is_empty():
		return
	var file := ConfigFile.new()
	for key in _seen:
		file.set_value(SECTION, key, true)
	file.save(_path)


## Unseen hint for the current turn ("" = none): the goal first, then what my turn asks of me.
func for_view(view: TableView) -> String:
	if view.kind() == "lesson" or view.me() < 0 or view.phase() != "playing":
		return ""
	if not bool(view.seat(view.me()).get("alive", true)):
		return ""
	var phase := view.deal_phase()
	if phase != "open" and phase != "reply":
		return ""
	if not is_seen("goal"):
		return "goal"
	if not view.is_my_turn():
		return ""
	var id := "open"
	if phase == "reply":
		id = "mandatory" if bool(view.deal().get("mandatory", false)) else "reply"
	return "" if is_seen(id) else id


## Placeholder values for the texts: whose packet is on the table and the claim.
static func values(view: TableView) -> Dictionary:
	var d := view.deal()
	return {"name": view.seat_name(int(d.get("last", -1))), "claim": Cards.plural_nominative(int(d.get("claim", -1)))}
