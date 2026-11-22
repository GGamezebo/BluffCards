extends TestCase

## Phone safe area: the column stays on screen at full width; only cut-outs that overlap it count.

const MARGIN := "Layout/Main/Column/Surface/Margin"


## The table with a phone's safe area set before it enters the tree, as on a device.
func _open(canvas: Vector2i, safe: Rect2) -> Node:
	var viewport := SubViewport.new()
	viewport.size = canvas
	tree.root.add_child(viewport)
	var scene: Node = load("res://src/game/scenes/table/table.tscn").instantiate()
	scene.get_node(MARGIN).set("preview_safe_area", safe)
	viewport.add_child(scene)
	scene.initialize(scene._default_data())
	for i in 8:
		await tree.process_frame
	return scene


func _close(scene: Node) -> void:
	scene.deinit()
	scene.get_parent().queue_free()
	await tree.process_frame


func _margins(margin: MarginContainer) -> Array[int]:
	var out: Array[int] = []
	for side in ["margin_left", "margin_top", "margin_right", "margin_bottom"]:
		out.append(margin.get_theme_constant(side))
	return out


func test_phone_column_stays_on_screen() -> void:
	# A 1080×2400 phone: the status bar and the camera hole take the top, the gesture bar the bottom.
	var scene := await _open(Vector2i(720, 1600), Rect2(0, 53, 720, 1500))
	var margin := scene.get_node(MARGIN) as MarginContainer
	var frame := margin.get_node("Frame") as Control
	expect_eq(_margins(margin), [10, 53, 10, 47] as Array[int], "only the bars push the content in")
	expect(is_equal_approx(margin.get_global_rect().position.x, 0.0), "the column starts at the screen edge")
	expect(is_equal_approx(margin.size.x, 720.0), "the column takes the whole width")
	var screen := Rect2(Vector2.ZERO, Vector2(720, 1600))
	expect(screen.encloses(frame.get_global_rect()), "the content stays on screen")
	expect(frame.size.x >= 699.0, "the content is not squeezed")
	await _close(scene)


func test_side_cutout_pushes_the_content_in() -> void:
	var scene := await _open(Vector2i(720, 1600), Rect2(16, 0, 688, 1600))
	var margin := scene.get_node(MARGIN) as MarginContainer
	var frame := margin.get_node("Frame") as Control
	expect_eq(_margins(margin), [16, 24, 16, 24] as Array[int], "side cut-outs keep the content clear")
	expect(is_equal_approx(frame.get_global_rect().position.x, 16.0), "the content starts past the cut-out")
	await _close(scene)


func test_cutouts_wider_than_the_slack_stay_bounded() -> void:
	# The safe width is narrower than the content needs: the column spills, the insets must not grow.
	var scene := await _open(Vector2i(720, 1600), Rect2(40, 0, 640, 1600))
	var margin := scene.get_node(MARGIN) as MarginContainer
	var frame := margin.get_node("Frame") as Control
	var sides := [margin.get_theme_constant("margin_left"), margin.get_theme_constant("margin_right")]
	expect(sides.max() <= 40, "insets never exceed the cut-outs")
	var screen := Rect2(Vector2.ZERO, Vector2(720, 1600)).grow(0.5)
	expect(screen.encloses(frame.get_global_rect()), "the content stays on screen")
	await _close(scene)


func test_wide_stage_ignores_cutout_outside_it() -> void:
	# A landscape phone: the camera hole on the left lies outside the centred stage.
	var scene := await _open(Vector2i(2880, 1280), Rect2(90, 0, 2790, 1280))
	var margin := scene.get_node(MARGIN) as MarginContainer
	expect(margin.get_global_rect().position.x > 90.0, "the stage is centred away from the cut-out")
	expect_eq(margin.get_theme_constant("margin_left"), 10, "no inset for a cut-out the stage does not overlap")
	await _close(scene)
