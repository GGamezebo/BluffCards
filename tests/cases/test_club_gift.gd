extends TestCase

const Sync = preload("res://tests/cases/test_history_sync.gd")


static func snapshot(total := 0, claimed := false, days := 0) -> Dictionary:
	var rewards := []
	for value in [5, 5, 10, 10, 15, 15, 40]:
		rewards.append({"kind": "chips", "amount": value})
	var slot := (total - int(claimed)) % 7 + 1
	var now := 1767225600 + days * 86400
	return {"day": Time.get_date_string_from_unix_time(now), "scheduleId": "v1", "claimed": claimed,
		"total": total, "slot": slot, "amount": rewards[slot - 1].amount, "rewards": rewards,
		"serverNowMs": now * 1000, "nextUtcMs": (now + 86400) * 1000, "balance": 100 + total * 5}


func test_cycle() -> void:
	var gift := ClubGift.new()
	expect(gift.apply_snapshot(snapshot(7, true)), "seventh claimed")
	expect_eq([gift.slot, gift.amount], [7, 40], "final envelope")
	expect(not gift.apply_snapshot(snapshot(7)), "same day stays closed")
	expect(gift.apply_snapshot(snapshot(7, false, 9)), "next visit")
	expect_eq(gift.slot, 1, "new cycle")
	var bad := snapshot(8, true, 9)
	bad.balance = null
	expect(not gift.apply_snapshot(bad), "unknown balance")
	expect_eq(gift.total, 7, "invalid view leaves progress intact")


func test_claim_once() -> void:
	var sync := Sync.new()
	var online := sync._online()
	var gift := ClubGift.new()
	online.gift = gift
	sync._sign_in(online, "qa", 0)
	online._client.answer("bc_club_gift", snapshot())
	var token := RefCounted.new()
	for i in 2:
		online._claim_gift(gift.day, gift.schedule_id, gift.total, token)
	expect_eq(online._client.waiting("bc_club_gift_claim").size(), 1, "single request")
	online._client.answer("bc_club_gift_claim", {"error": "busy"})
	expect_eq(gift.state, ClubGift.State.RECONCILING, "check a lost response")
	online._client.answer("bc_club_gift", snapshot(1, true))
	expect_eq(gift.state, ClubGift.State.CLAIMED, "already paid")
	online._load_gift()
	online._forget_session()
	online._client.answer("bc_club_gift", snapshot(1, true))
	expect(not gift.available(), "late response after logout")
	online.free()
