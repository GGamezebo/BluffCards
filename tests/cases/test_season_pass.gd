extends TestCase


func test_owned_pass_rewards_and_equipment() -> void:
	var profile := PlayerProfile.new()
	profile.apply({"user_id":"p","pass":{"season":2, "score":5, "owned":["back:deco","phrase:bravo"],
		"equipped":{"back":"back:deco"}, "steps":[{"need":2,"key":"phrase:bravo"},
		{"need":5,"key":"back:deco"},{"need":9,"key":"cloth:blue"}]}})
	var panel := load("res://src/game/scenes/lobby/pass_panel.tscn").instantiate() as Control
	tree.root.add_child(panel)
	panel.setup(profile)
	panel._open(false)
	var calls: Array = []
	panel.ev_equip.connect(func(slot: String, key: String) -> void: calls.append([slot,key]))
	panel._select(2)
	panel._use()
	expect(calls.is_empty(), "locked cloth")
	panel._select(1)
	panel._use()
	expect_eq(calls, [["back",""]], "remove owned back")
	expect(profile.owns("phrase:bravo"), "earned phrase")
	expect(not profile.owns("throw:star"), "locked throw")
	panel._open(true)
	expect_eq(panel._steps.size(), 2, "inventory omits locked prizes")
	profile.apply({"user_id":"other"})
	panel.setup(profile)
	expect(not panel.visible and not profile.owns("phrase:bravo"), "no account leak")
	panel.queue_free()
	await tree.process_frame
