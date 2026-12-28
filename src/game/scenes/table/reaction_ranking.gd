class_name ReactionRanking
extends RefCounted

## Orders the open reactions of one category for the rows of the reactions sheet: most used first
## (`ReactionUsage.score`), ties and the unused by the usage's default list, then by number.


## `ids` = open numbers of `kind`; `usage` may be null (pure defaults). Returns a new array.
static func order(ids: Array[int], kind: String, usage: ReactionUsage) -> Array[int]:
	var out: Array[int] = ids.duplicate()
	var defaults: Array[int] = _defaults(kind, usage)
	out.sort_custom(func(a: int, b: int) -> bool:
		var sa := usage.score(kind, a) if usage != null else 0.0
		var sb := usage.score(kind, b) if usage != null else 0.0
		if not is_equal_approx(sa, sb):
			return sa > sb
		var ra := _rank(defaults, a)
		var rb := _rank(defaults, b)
		return ra < rb if ra != rb else a < b)
	return out


## The first `slots` of `order(...)`.
static func top(ids: Array[int], kind: String, usage: ReactionUsage, slots: int) -> Array[int]:
	var ordered := order(ids, kind, usage)
	var out: Array[int] = []
	for i in mini(ordered.size(), maxi(0, slots)):
		out.append(ordered[i])
	return out


static func _defaults(kind: String, usage: ReactionUsage) -> Array[int]:
	var out: Array[int] = []
	if usage == null:
		return out
	var list := usage.default_phrases if kind == "phrase" else usage.default_icons
	for key in list:
		if ReactionUsage.kind_of(key) == kind:
			out.append(ReactionUsage.id_of(key))
	return out


static func _rank(defaults: Array[int], id: int) -> int:
	var at := defaults.find(id)
	return at if at >= 0 else defaults.size()
