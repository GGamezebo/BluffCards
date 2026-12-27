class_name RewardSet
extends Resource

## Looks of every kind of level reward this version knows.

@export var looks: Array[RewardLook] = []


func look_of(kind: String) -> RewardLook:
	for look in looks:
		if look.kind == kind:
			return look
	return null


static func key_of(item: Dictionary) -> String:
	return "%s:%s" % [item.get("kind", ""), item.get("id", "")]
