extends TestCase

const Fixture = preload("res://tests/cases/test_club_gift.gd")


func test_gift_dialog() -> void:
	var dialog: GiftDialog = load("res://src/game/scenes/lobby/club_gift/gift_dialog.tscn").instantiate()
	dialog.events = OnlineEvents.new()
	dialog.gift = ClubGift.new()
	dialog.tilt = Tilt.new()
	var heard := []
	dialog.sfx.ev_played.connect(func(sound: SfxCue, _step: int) -> void: heard.append(sound))
	dialog.hide()
	tree.root.add_child(dialog)
	var tokens := []
	dialog.events.ev_claim_club_gift.connect(func(_day: String, _id: String, _total: int, token: RefCounted) -> void:
		tokens.append(token)
		dialog.gift.set_state(ClubGift.State.CLAIMING))
	dialog.gift.apply_snapshot(Fixture.snapshot(2))
	dialog.open_gift(null)
	await tree.process_frame
	await tree.process_frame
	var rect := dialog.panel.get_global_rect()
	expect(dialog.tilt.wanted, "listen while open")
	dialog.tilt.lean = Vector2.ONE
	await tree.process_frame
	await tree.process_frame
	expect(dialog.hero.offset_transform_position.x > 0 and dialog.rays.offset_transform_position.x < 0, "relative motion")
	dialog.static_mode = true
	expect(not dialog.tilt.wanted and dialog.hero.offset_transform_position == Vector2.ZERO, "static")
	dialog.static_mode = false
	expect_eq(dialog.price.text, "+10", "server amount")
	expect(dialog.slots[1].mark.visible and not dialog.slots[2].mark.visible, "two collected")
	dialog.primary_button.pressed.emit()
	dialog.primary_button.pressed.emit()
	expect(dialog.primary_button.disabled and tokens.size() == 1, "pending")
	dialog.close()
	dialog.open_gift(null)
	dialog.gift.apply_snapshot(Fixture.snapshot(3, true))
	dialog.events.ev_club_gift_result.emit(tokens[0], 10)
	await tree.process_frame
	await tree.process_frame
	expect_eq(dialog.panel.get_global_rect(), rect, "stable bounds")
	expect(dialog.slots[2].mark.visible and dialog._flight == null, "no replay")
	dialog.gift.apply_snapshot(Fixture.snapshot(6, false, 4))
	expect_eq(dialog.hero.texture, dialog.golden, "seventh")
	dialog.open_gift(dialog.primary_button)
	dialog.primary_button.pressed.emit()
	dialog.gift.apply_snapshot(Fixture.snapshot(7, true, 4))
	dialog.events.ev_club_gift_result.emit(tokens.back(), 40)
	expect_eq(dialog._effects.size(), 7, "seal and five chips for the final gift")
	expect_eq(heard, [dialog.seal_cue], "paper on confirmed claim")
	await tree.create_timer(1.0).timeout
	expect_eq(heard, [dialog.seal_cue, dialog.cue, dialog.chips_cue], "opening then contact")
	expect_eq(dialog.sfx.bus, &"SFX", "independent of music")
	dialog.close()
	expect(dialog._effects.is_empty() and not dialog.tilt.wanted, "clean close")
	dialog.gift.clear()
	expect(not dialog.visible, "logout")
	dialog.free()


func test_gift_is_independent_from_contracts() -> void:
	var scene: Node = load("res://src/game/scenes/lobby/lobby.tscn").instantiate()
	var home: HomeWindow = scene.home_window
	home.gift = ClubGift.new()
	scene.gift_dialog.gift = home.gift
	home.contracts_row.contracts = DailyContracts.new()
	tree.root.add_child(scene)
	home.set_first_visit(false)
	home.set_lesson_done(false)
	home.gift.apply_snapshot(Fixture.snapshot())
	expect(not home.plaque.visible, "lesson takes precedence")
	home.set_lesson_done(true)
	expect(home.plaque.visible and home.gift_button.visible, "gift entry after lesson")
	expect(not home.contracts_row.chevron.visible, "compact")
	home.contracts_row.contracts.state = DailyContracts.State.OFF
	home.contracts_row.contracts.emit_changed()
	expect(home.plaque.visible and not home.contracts_row.visible, "gift alone")
	home.gift.clear()
	expect(not home.plaque.visible, "both disabled")
	home.contracts_row.contracts.reset()
	expect(home.plaque.visible and home.contracts_row.chevron.visible, "full width restored")
	scene.free()


func test_club_bonus_uses_the_server_offer() -> void:
	var dialog: GiftDialog = load("res://src/game/scenes/lobby/club_gift/gift_dialog.tscn").instantiate()
	dialog.events = OnlineEvents.new()
	dialog.gift = ClubGift.new()
	tree.root.add_child(dialog)
	var offer := Fixture.snapshot(6)
	offer.bonus = 10
	offer.amount = 44
	offer.rewards[6].amount = 44
	expect(dialog.gift.apply_snapshot(offer), "priced schedule")
	dialog.open_gift(null)
	expect_eq([dialog.price.text, dialog.bonus_label.text], ["+44", "↑10%"], "no double multiplication")
	dialog.gift.apply_snapshot(Fixture.snapshot(6, false, 1))
	expect(not dialog.bonus_label.visible, "legacy response")
	dialog.free()
	var profile := PlayerProfile.new()
	profile.apply({"club_bonus": 20, "level": 10})
	expect_eq(profile.club_bonus, 20, "server tier")
	var looks: RewardSet = load("res://src/common/rewards/reward_set.tres")
	for tier in [10, 20, 30, 40, 50]:
		expect_eq(looks.words_of({"kind": "club", "id": str(tier)}), "+%d%%" % tier, "level bonus preview")
