class_name AwardSet
extends Resource

## Looks of all bonuses by id. A kind this client does not know yet gets `unknown`: its chips still show.

@export var looks: Array[AwardLook] = []
@export var unknown: AwardLook


func of(id: String) -> AwardLook:
	for look in looks:
		if look.id == id:
			return look
	return unknown


## Awards as the server sends them ({id, count, coins}) → only those that brought chips.
static func paid(raw: Variant) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if raw is Array:
		for item: Variant in raw:
			if item is Dictionary and int(item.get("coins", 0)) > 0:
				out.append(item)
	return out


static func total(items: Array[Dictionary]) -> int:
	var sum := 0
	for item in items:
		sum += int(item["coins"])
	return sum


## [seat, id] of the rarest award of a finished table ([] without awards); ties: the better place, then
## the order of `looks`. `awards` = seat → items, `placements` = groups of seats from the first place.
func rarest(awards: Dictionary, placements: Array) -> Array:
	var best: Array = []
	var best_share := INF
	for group: Array in placements:
		for seat: Variant in group:
			var have := {}
			for item in paid(awards.get(str(int(seat)))):
				have[str(item.get("id", ""))] = true
			for look in looks:
				if have.has(look.id) and look.share < best_share:
					best_share = look.share
					best = [int(seat), look.id]
	return best
