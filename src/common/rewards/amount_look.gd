class_name AmountLook
extends RewardLook

## Counted prizes (chips, tickets): the server has paid the amount by the id of the grant, the client only tells of
## it. Such prizes stand in `PlayerProfile.level_grants`, not in the inventory. The catalogue has none yet.

## Words with the amount: «+%d фишек».
@export var amount_words: String = "+%d"
## The sign of every amount of this kind.
@export var sign_picture: Texture2D


func words_of(item: Dictionary) -> String:
	var amount := int(item.get("amount", 0))
	return tr(amount_words) % amount if amount > 0 else ""


func picture(_id: String) -> Texture2D:
	return sign_picture
