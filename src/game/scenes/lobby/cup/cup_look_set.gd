class_name CupLookSet
extends Resource

## Looks of the paid trophies from the cheapest to the most prestigious. A catalog with another
## number of fees spreads over them: the cheapest fee takes the first look, the dearest the last.

@export var looks: Array[CupLook] = []


## Look of the fee `index` of `count` fees (ascending); a default look when the set is empty.
func look_for(index: int, count: int) -> CupLook:
	if looks.is_empty():
		return CupLook.new()
	if count <= 1:
		return looks[0]
	var at := roundi(float(clampi(index, 0, count - 1)) * (looks.size() - 1) / (count - 1))
	return looks[at]
