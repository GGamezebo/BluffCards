extends RefCounted

## Contextual hints for new players at a public quick table (pure logic, no nodes).
## `completed_games` of the server view: 0 = full hints, 1 = sparse (only what matters), 2+ or missing
## = none. Spectators, series (tournament), friends rooms and lessons never get hints.
## The table shows the text in the title plate instead of the table's name and brightens the
## relevant light a little on the first game; it holds no timers and never blocks a move.

enum Level { NONE, SPARSE, FULL }

## What the hint points at: the table brightens the matching light.
const FOCUS_NONE := ""
const FOCUS_HAND := "hand"
const FOCUS_PICKER := "picker"
const FOCUS_ACTION := "action"
const FOCUS_CHECK := "check"

## First game, until the player's first own turn comes.
const TEXT_GOAL := "Избавься от всех карт"
const TEXT_PICK_CARDS := "Выбери карты из руки"
const TEXT_PICK_RANK := "Назови ранг. Можно блефовать"
const TEXT_DECLARE := "Нажми «Объявить»"
const TEXT_TRANSFER := "Нажми «Перевести»"
const TEXT_REPLY := "Нажми «?» или выбери карты"
const TEXT_FORCED := "Нажми на карту с «?»"
const TEXT_REVEAL := "Вскрываем одну карту"
const TEXT_FOUR := "Четвёрка даёт минус"


## The hint level of a table view (`TableView.data`).
static func level_for(data: Dictionary) -> int:
	if str(data.get("kind", "public")) != "public" or str(data.get("mode", "quick")) != "quick":
		return Level.NONE
	if int(data.get("me", -1)) < 0 or not data.has("completed_games"):
		return Level.NONE
	match int(data.get("completed_games", 2)):
		0:
			return Level.FULL
		1:
			return Level.SPARSE
	return Level.NONE


## One hint: `{"text": String, "focus": String}`; empty text = show the table's own title.
## `ctx`: `deal_phase`, `my_turn` (can act right now), `mandatory`, `selected` (count), `claim` (rank
## or -1), `moved` (the player already had a turn), `note` ("four" while a four is fresh).
static func hint(level: int, ctx: Dictionary) -> Dictionary:
	var none := {"text": "", "focus": FOCUS_NONE}
	if level == Level.NONE:
		return none
	var full := level == Level.FULL
	var dphase := str(ctx.get("deal_phase", ""))
	var note := str(ctx.get("note", ""))
	if note == "goal" and full:
		return {"text": TEXT_GOAL, "focus": FOCUS_NONE}
	if note == "four":
		return {"text": TEXT_FOUR, "focus": FOCUS_NONE}
	if dphase == "reveal":
		return {"text": TEXT_REVEAL, "focus": FOCUS_NONE} if full else none
	if not bool(ctx.get("my_turn", false)):
		if full and not bool(ctx.get("moved", false)) and dphase in ["open", "reply", ""]:
			return {"text": TEXT_GOAL, "focus": FOCUS_NONE}
		return none
	var selected := int(ctx.get("selected", 0))
	var claim := int(ctx.get("claim", -1))
	if dphase == "open":
		if not full:
			return none
		if selected == 0:
			return {"text": TEXT_PICK_CARDS, "focus": FOCUS_HAND}
		if claim < 0:
			return {"text": TEXT_PICK_RANK, "focus": FOCUS_PICKER}
		return {"text": TEXT_DECLARE, "focus": FOCUS_ACTION}
	if dphase == "reply":
		if bool(ctx.get("mandatory", false)):
			return {"text": TEXT_FORCED, "focus": FOCUS_CHECK}
		if selected > 0:
			return {"text": TEXT_TRANSFER, "focus": FOCUS_ACTION} if full else none
		return {"text": TEXT_REPLY, "focus": FOCUS_CHECK}
	return none
