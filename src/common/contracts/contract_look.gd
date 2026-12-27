class_name ContractLook
extends Resource

## How one kind of goal of «Контракты дня» looks. What counts, how much and for how many chips is the
## server's (server/ts/src/contracts.ts).

## Kind of the server's goal: "bluff", "catch", "pile"…
@export var kind: String = ""
@export var icon: Texture2D
## Short title; `{min}` = the threshold of one game (a pile from {min} cards).
@export var title: String = ""
## The condition in a few words; `{need}` = how many, `{min}` as above.
@export var hint: String = ""


func title_of(goal: Dictionary) -> String:
	return tr(title).format(_numbers(goal))


func hint_of(goal: Dictionary) -> String:
	return tr(hint).format(_numbers(goal))


static func _numbers(goal: Dictionary) -> Dictionary:
	return {"need": int(goal.get("need", 1)), "min": int(goal.get("min", 0))}
