extends TestCase

## Geometry of the hand (`HandFan`): an open arc for a short hand, straighter with more ranks and rows.

const AREA := Vector2(652, 260)
var _cfg: HandFanConfig = load("res://src/game/scenes/table/hand_fan.tres")


func test_short_hand_is_a_symmetric_arc() -> void:
	var fan := HandFan.fit(7, 1, AREA, _cfg)
	expect(fan.angle(0) < -0.15 and is_equal_approx(fan.angle(0), -fan.angle(6)), "outer cards lean out evenly")
	expect(is_zero_approx(fan.angle(3)), "the middle card stands upright")
	for i in 3:
		expect(fan.center(i, 0).y > fan.center(i + 1, 0).y, "the arc rises to its middle")
		expect(is_equal_approx(fan.center(i, 0).y, fan.center(6 - i, 0).y), "both sides are level")


func test_more_ranks_and_rows_straighten_the_fan() -> void:
	var previous := HandFan.fit(7, 1, AREA, _cfg).spread
	for columns in range(8, 14):
		var spread := HandFan.fit(columns, 1, AREA, _cfg).spread
		expect(spread < previous, "%d ranks stand straighter" % columns)
		previous = spread
	previous = HandFan.fit(7, 1, AREA, _cfg).spread
	for rows in range(2, 5):
		var spread := HandFan.fit(7, rows, AREA, _cfg).spread
		expect(spread < previous, "%d rows stand straighter" % rows)
		previous = spread


func test_every_hand_fits_its_area() -> void:
	for area: Vector2 in [AREA, Vector2(652, 400), Vector2(1040, 190)]:
		for columns in range(1, 14):
			for rows in range(1, 5):
				var fan := HandFan.fit(columns, rows, area, _cfg)
				expect(fan.card_size.y > 60.0 and fan.card_size.y <= _cfg.max_height, "cards keep a sane size")
				expect(is_equal_approx(fan.card_size.x / fan.card_size.y, _cfg.aspect), "cards keep their proportions")
				for column in [0, columns - 1]:
					for corner: Vector2 in [Vector2(-0.5, -0.5), Vector2(0.5, -0.5), Vector2(-0.5, 0.5), Vector2(0.5, 0.5)]:
						var point := fan.center(column, 0) + (corner * fan.card_size).rotated(fan.angle(column))
						expect(point.x > -1.0 and point.x < area.x + 1.0, "%dx%d stays inside the sides" % [columns, rows])
						expect(point.y > -1.0, "%dx%d stays below the top" % [columns, rows])
						if rows == 1:
							expect(point.y < area.y + 1.0, "a single row is shown whole")
