class_name RewardSet
extends Resource

## Looks of every kind of level reward this version knows.

@export var looks: Array[RewardLook] = []


func look_of(kind: String) -> RewardLook:
	for look in looks:
		if look.kind == kind:
			return look
	return null


## Words of a row of the server's catalogue, "" = this version cannot show it.
func words_of(item: Dictionary) -> String:
	var look := look_of(str(item.get("kind", "")))
	return look.words_of(item) if look != null else ""


static func key_of(item: Dictionary) -> String:
	return "%s:%s" % [item.get("kind", ""), item.get("id", "")]
