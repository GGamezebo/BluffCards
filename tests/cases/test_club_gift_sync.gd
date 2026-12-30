extends TestCase

const Fixture = preload("res://tests/cases/test_club_gift.gd")
const Sync = preload("res://tests/cases/test_history_sync.gd")


func test_old_read_and_missing_rpc() -> void:
	var sync := Sync.new()
	var online := sync._online()
	var gift := ClubGift.new()
	online.gift = gift
	sync._sign_in(online, "qa", 0)
	online._take_balance(online._next_request(), {"balance": 900})
	online._client.answer("bc_club_gift", Fixture.snapshot())
	expect_eq(online.profile.balance, 900, "old gift cannot undo newer balance")
	online._load_gift()
	online._client.last_error = "RPC function not found"
	online._client.answer("bc_club_gift", {"error": "rpc"})
	expect(not gift.available(), "old server")
	online.free()


func test_rollover_and_retry() -> void:
	var sync := Sync.new()
	var online := sync._online()
	var gift := ClubGift.new()
	online.gift = gift
	sync._sign_in(online, "qa", 0)
	online._client.answer("bc_club_gift", Fixture.snapshot())
	gift.due_msec = 0
	online._claim_gift(gift.day, gift.schedule_id, gift.total, RefCounted.new())
	expect_eq(online._client.waiting("bc_club_gift_claim").size(), 0, "expired tap")
	online._client.answer("bc_club_gift", Fixture.snapshot(0, false, 1))
	expect_eq(gift.day, "2026-01-02", "new day needs a fresh press")
	online._claim_gift(gift.day, gift.schedule_id, gift.total, RefCounted.new())
	online._client.answer("bc_club_gift_claim", {"error": "busy"})
	online._client.answer("bc_club_gift", Fixture.snapshot(0, false, 1))
	expect_eq(gift.state, ClubGift.State.RETRY, "unpaid after reconciliation")
	online._load_gift()
	online._client.answer("bc_club_gift", {"error": "off"})
	expect(not gift.available(), "feature disabled")
	online.free()
