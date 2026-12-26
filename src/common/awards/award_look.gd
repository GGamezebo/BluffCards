class_name AwardLook
extends Resource

## How one kind of «Бонусы мастерства» looks: the table's flash and the result share it. Which moves
## earn it, prices and limits are the server's (server/ts/src/awards.ts).

## Id of the server's rule.
@export var id: String = ""
@export var icon: Texture2D
@export var title: String = ""
## What it was given for, a few words.
@export var hint: String = ""
## Share of players who get it in a game (server `npm run balance`): the rarest one glints on the result.
@export_range(0.0, 1.0) var share: float = 1.0


## «Детектив · поймал на лжи ×3 · +3».
func words(count: int, coins: int) -> String:
	var why := tr(hint) + (" ×%d" % count if count > 1 else "")
	return "%s · %s · +%d" % [tr(title), why, coins]
