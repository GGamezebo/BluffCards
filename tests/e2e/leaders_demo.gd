extends RefCounted

## Answers of RPC bc_leaders for screenshots and tests, with the names and numbers of the approved
## mock-up (.claude/plans/progress). `answer("season", "all", "far")`: me = far | top | none.

const ME := "Вы"
const TOPS := {
	"season": [["Донна Роза", 67, 1240], ["Рыжий Лис", 35, 1105], ["Мадам Вуаль", 19, 968], ["Ира", 12, 812], ["Макс", 34, 790], ["Капитан", 39, 764], ["Жемчужина", 4, 731], ["Тихон", 33, 702], ["Скарлетт", 25, 680], ["Олег", 11, 655], ["Барон", 18, 641], ["Ада", 16, 630]],
	"hall": [["Граф", 48, 9840], ["Мадам Вуаль", 19, 9215], ["Старый Лев", 44, 8760], ["Донна Роза", 67, 8130], ["Капитан", 39, 7905], ["Леди Перл", 10, 7640], ["Барон", 18, 7215], ["Ира", 12, 6980], ["Рыжий Лис", 35, 6850], ["Ада", 16, 6420], ["Тихон", 33, 6310], ["Макс", 34, 6190]],
	"rich": [["Сеньор", 20, 4812000], ["Ада", 30, 3960000], ["Барон", 18, 3275000], ["Граф", 48, 2840000], ["Донна Роза", 67, 2615000], ["Олег", 11, 2390000], ["Леди Перл", 10, 2204000], ["Скарлетт", 25, 1980000], ["Макс", 34, 1875000], ["Капитан", 39, 1790000], ["Ира", 12, 1720000], ["Тихон", 33, 1655000]],
}
const NEAR := {
	"season": [246, [["Тихая Выдра", 54, 124], ["Борис", 2, 121], [ME, 15, 118], ["Маша", 56, 115], ["Вера", 55, 110]]],
	"hall": [311, [["Шериф", 34, 362], ["Кармен", 64, 355], [ME, 15, 349], ["Борис", 2, 340], ["Лола", 62, 331]]],
	"rich": [186, [["Лола", 62, 25900], ["Маша", 56, 25100], [ME, 15, 24500], ["Шериф", 34, 24150], ["Борис", 2, 23800]]],
}
const FRIENDS := [["Тихон", 33, 702], ["Тихая Выдра", 54, 124], ["Борис", 2, 121], [ME, 15, 118], ["Маша", 56, 115], ["Вера", 55, 110], ["Лола", 62, 84]]


static func answer(board: String, scope: String, me: String) -> Dictionary:
	if board in ["mastery", "streak"]:
		var data := answer("season", scope, me)
		data.board = board
		for row in data.rows + data.near:
			row.score = 7800 - int(row.rank) * 17 if board == "mastery" else maxi(1, 17 - int(row.rank))
		return data
	var rows: Array = []
	var near: Array = []
	if scope == "friends":
		rows = _rows(1, FRIENDS)
	else:
		var top: Array = (TOPS[board] as Array).duplicate(true)
		if me == "top":
			top[6] = [ME, 15, top[6][2]]
		rows = _rows(1, top.slice(0, 12 if me == "top" else 10))
		if me == "far":
			near = _rows(NEAR[board][0], NEAR[board][1])
	var mine: Variant = null
	var goal: Variant = null
	var above: Dictionary = {}
	for row: Dictionary in (rows if near.is_empty() else near):
		if row["me"]:
			mine = row
			if not above.is_empty():
				goal = {"place": above["rank"], "need": above["score"] - row["score"] + 1}
		above = row
	return {"board": board, "scope": scope, "rows": rows, "near": near, "me": mine, "goal": goal,
		"season": {"number": 3, "ends_in_sec": 12 * 86400 + 3600}}


static func _rows(first: int, people: Array) -> Array:
	var rows: Array = []
	for i in people.size():
		rows.append({"rank": first + i, "user_id": "u%d" % (first + i), "name": people[i][0], "avatar": people[i][1],
			"score": people[i][2], "me": people[i][0] == ME})
	return rows
