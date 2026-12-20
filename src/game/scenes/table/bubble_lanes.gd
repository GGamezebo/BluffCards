class_name BubbleLanes
extends RefCounted

## Keeps the speech bubbles of neighbouring seats apart (pure geometry, global pixels). A claim
## («Короли!») and a single reaction can share a row or stack. Extra reactions rise into free
## room above, its tail stretched down to its own portrait. No room above the seat layer or a tail
## that cannot reach its portrait past the claim: the reaction hides rather than cover the claim.
## Bubbles that touch nothing stay where they are.

## Half the width of a tail column.
const TAIL_HALF := 8.0


## `items`: {body: Rect2 (the bubble at its own place), tip: Vector2 (tail tip, global), inset: float
## (the tail keeps this far from the bubble's corners), span: Vector2 (x range of its portrait),
## grade: bool (a claim)}. `blockers`: rects a risen bubble must not cover (portraits). `top`: the
## highest y a bubble may reach. Returns per item {dy, tail_x, hidden}.
static func resolve(items: Array, blockers: Array, top: float, gap: float) -> Array:
	if items.size() == 2 and items[0].has("limits") and items[0]["grade"] != items[1]["grade"]:
		var first := 0 if items[0]["grade"] else 1
		var pair := _pair(items[first], items[1 - first], blockers, top, gap)
		if not pair.is_empty():
			if first == 1:
				pair.reverse()
			return pair
	var out: Array = []
	var placed: Array[Rect2] = []
	for item: Dictionary in items:
		var tip: Vector2 = item["tip"]
		out.append({"dy": 0.0, "tail_x": tip.x, "hidden": false})
		if item["grade"]:
			placed.append_array(_zones(item, 0.0, tip.x))
	for i in items.size():
		var item: Dictionary = items[i]
		if item["grade"]:
			continue
		var lane := _lane(item, placed, blockers, top, gap)
		out[i] = lane
		if not lane["hidden"]:
			placed.append_array(_zones(item, lane["dy"], lane["tail_x"]))
	return out


## Slide the claim away from the reaction, keeping its tip over the speaker. If the
## seats are too close, use the free space below the claim to make room above it.
static func _pair(claim: Dictionary, reply: Dictionary, blockers: Array, top: float, gap: float) -> Array:
	var body: Rect2 = claim["body"]
	var other: Rect2 = reply["body"]
	var tip: Vector2 = claim["tip"]
	var speaker: Vector2 = reply["tip"]
	if _hit(_zones(claim, 0.0, tip.x), _zones(reply, 0.0, speaker.x), gap) < 0:
		return []
	var span: Vector2 = claim["span"]
	var inset: float = claim["inset"]
	var right := speaker.x > tip.x
	var x := other.position.x - gap - body.size.x if right else other.end.x + gap
	var limits: Vector2 = claim["limits"]
	var center := (span.x + span.y) * 0.5
	var dx := x - body.position.x
	var dy := 0.0
	var lift := 0.0
	if x < limits.x or x + body.size.x > limits.y or center < x + inset or center > x + body.size.x - inset:
		var target: Vector2 = reply["span"]
		speaker.x = clampf((target.x + target.y) * 0.5, other.position.x + reply["inset"], other.end.x - reply["inset"])
		dx = clampf(center - body.size.x * 0.5, limits.x, limits.y - body.size.x) - body.position.x
		dy = maxf(0.0, top + other.size.y + gap - body.position.y)
		lift = body.position.y + dy - gap - other.end.y
		var shifted := Rect2(body.position + Vector2(dx, dy), Vector2(body.size.x, tip.y - body.position.y))
		var raised := Rect2(other.position + Vector2(0.0, lift), other.size)
		var tail := Rect2(speaker.x - TAIL_HALF, raised.end.y, TAIL_HALF * 2.0, speaker.y - other.end.y)
		if lift > 0.0 or tail.grow(gap).intersects(shifted):
			return []
		for face: Rect2 in blockers:
			if shifted.intersects(face) or raised.intersects(face) or tail.intersects(face):
				return []
	return [
		{"dx": dx, "dy": dy, "tail_x": center, "hidden": false},
		{"dx": 0.0, "dy": lift, "tail_x": speaker.x, "hidden": false},
	]


static func _lane(item: Dictionary, placed: Array[Rect2], blockers: Array, top: float, gap: float) -> Dictionary:
	var body: Rect2 = item["body"]
	var tip: Vector2 = item["tip"]
	var dy := 0.0
	var tail_x := tip.x
	for _round in placed.size() + 2:
		var hit := _hit(_zones(item, dy, tail_x), placed, gap)
		if hit < 0:
			break
		var obstacle := placed[hit]
		var shifted := Rect2(body.position + Vector2(0.0, dy), body.size)
		if dy == 0.0 or shifted.grow(gap).intersects(obstacle):
			dy = obstacle.position.y - gap - body.end.y
		else:
			tail_x = _free_tail_x(item, obstacle, gap)
			if is_nan(tail_x):
				return {"dy": dy, "tail_x": tip.x, "hidden": true}
	if _hit(_zones(item, dy, tail_x), placed, gap) >= 0:
		return {"dy": dy, "tail_x": tip.x, "hidden": true}
	if dy < 0.0:
		var risen := Rect2(body.position + Vector2(0.0, dy), body.size)
		var blocked := risen.position.y < top
		for blocker: Rect2 in blockers:
			blocked = blocked or risen.intersects(blocker)
		if blocked:
			return {"dy": dy, "tail_x": tip.x, "hidden": true}
	return {"dy": dy, "tail_x": tail_x, "hidden": false, "extension": -dy}


## The bubble at `dy`: unmoved = body plus its short tail; risen = body plus the tail column down
## to the tip.
static func _zones(item: Dictionary, dy: float, tail_x: float) -> Array[Rect2]:
	var body: Rect2 = item["body"]
	var tip: Vector2 = item["tip"]
	if dy == 0.0:
		return [Rect2(body.position, Vector2(body.size.x, maxf(body.size.y, tip.y - body.position.y)))]
	var risen := Rect2(body.position + Vector2(0.0, dy), body.size)
	var column := Rect2(tail_x - TAIL_HALF, risen.end.y, TAIL_HALF * 2.0, maxf(0.0, tip.y - risen.end.y))
	return [risen, column]


static func _hit(zones: Array[Rect2], placed: Array[Rect2], gap: float) -> int:
	for zone in zones:
		for j in placed.size():
			if zone.grow(gap).intersects(placed[j]):
				return j
	return -1


## The tail's x beside `obstacle`, inside the bubble and over its own portrait; NAN = nowhere.
static func _free_tail_x(item: Dictionary, obstacle: Rect2, gap: float) -> float:
	var body: Rect2 = item["body"]
	var tip: Vector2 = item["tip"]
	var span: Vector2 = item["span"]
	var inset: float = item["inset"]
	var low := maxf(body.position.x + inset, span.x)
	var high := minf(body.end.x - inset, span.y)
	var best := NAN
	for x in [obstacle.position.x - gap - TAIL_HALF, obstacle.end.x + gap + TAIL_HALF]:
		if x >= low and x <= high and (is_nan(best) or absf(x - tip.x) < absf(best - tip.x)):
			best = x
	return best
