extends TestCase

## Geometry of the hand (`HandFan`): an open arc for a short hand, straighter with more ranks and rows;
## the cards themselves keep one size.

const AREA := Vector2(652, 260)
var _cfg: HandFanConfig = load("res://src/game/scenes/table/hand_fan.tres")


func _fit(columns: int, rows: int, area: Vector2 = AREA, cfg: HandFanConfig = _cfg) -> HandFan:
	return HandFan.fit(columns, rows, area, cfg, HandFan.card_height(area, cfg))


func test_short_hand_is_a_symmetric_arc() -> void:
	var fan := _fit(7, 1)
	expect(fan.angle(0) < -0.15 and is_equal_approx(fan.angle(0), -fan.angle(6)), "outer cards lean out evenly")
	expect(is_zero_approx(fan.angle(3)), "the middle card stands upright")
	for i in 3:
		expect(fan.center(i, 0).y > fan.center(i + 1, 0).y, "the arc rises to its middle")
		expect(is_equal_approx(fan.center(i, 0).y, fan.center(6 - i, 0).y), "both sides are level")


func test_more_ranks_and_rows_straighten_the_fan() -> void:
	var previous := _fit(7, 1).spread
	for columns in range(8, 14):
		var spread := _fit(columns, 1).spread
		expect(spread < previous, "%d ranks stand straighter" % columns)
		previous = spread
	previous = _fit(7, 1).spread
	for rows in range(2, 5):
		var spread := _fit(7, rows).spread
		expect(spread < previous, "%d rows stand straighter" % rows)
		previous = spread


func test_every_hand_fits_its_area() -> void:
	for area: Vector2 in [AREA, Vector2(652, 400), Vector2(1040, 190)]:
		for columns in range(1, 14):
			for rows in range(1, 5):
				var fan := _fit(columns, rows, area)
				expect(fan.card_size.y > 100.0 and fan.card_size.y <= _cfg.max_height, "cards keep a sane size")
				expect(is_equal_approx(fan.card_size.x / fan.card_size.y, _cfg.aspect), "cards keep their proportions")
				for column in [0, columns - 1]:
					for corner: Vector2 in [Vector2(-0.5, -0.5), Vector2(0.5, -0.5), Vector2(-0.5, 0.5), Vector2(0.5, 0.5)]:
						var point := fan.center(column, 0) + (corner * fan.card_size).rotated(fan.angle(column))
						expect(point.x > -1.0 and point.x < area.x + 1.0, "%dx%d stays inside the sides" % [columns, rows])
						expect(point.y > -1.0, "%dx%d stays below the top" % [columns, rows])
						if rows == 1:
							expect(point.y < area.y + 1.0, "a single row is shown whole")


func test_every_hand_has_cards_of_one_size() -> void:
	var open: HandFanConfig = load("res://src/game/scenes/table/hand_fan_open.tres")
	for cfg: HandFanConfig in [_cfg, open]:
		for area: Vector2 in [AREA, Vector2(652, 400), Vector2(1040, 190)]:
			var one := _fit(1, 1, area, cfg).card_size
			for columns in range(1, 14):
				for rows in range(1, 5):
					expect_eq(_fit(columns, rows, area, cfg).card_size, one, "%dx%d keeps the card size" % [columns, rows])


## The front row of an open hand never sinks deeper than its least visible share.
func test_an_open_hand_rests_low_but_in_sight() -> void:
	var open: HandFanConfig = load("res://src/game/scenes/table/hand_fan_open.tres")
	# Odd hands have an upright middle column to measure.
	for columns in range(1, 14, 2):
		for rows in range(1, 5):
			var fan := _fit(columns, rows, AREA, open)
			@warning_ignore("integer_division")
			var front := fan.center((columns - 1) / 2, rows - 1).y - fan.card_size.y * 0.5
			var least := open.front_visible[rows - 1]
			expect(AREA.y - front >= fan.card_size.y * least - 1.0, "%dx%d shows its front row" % [columns, rows])
