extends TestCase

## The time limit of requests, against a tiny server in the same process.
const LIMIT := 1.0
## A frame of a game that starts slowly: four of them are longer than the limit.
const SLOW_FRAME_MS := 300

var _server: TCPServer
var _peers: Array[StreamPeerTCP] = []
var _answers := true


func test_slow_frames_do_not_cut_a_request() -> void:
	var plain := NakamaHTTPAdapter.new()
	plain.timeout = int(LIMIT)
	expect(await _ask(plain, SLOW_FRAME_MS) is NakamaException, "by the clock the request is cut before its answer")
	var patient := PatientHttpAdapter.new()
	patient.limit_sec = LIMIT
	expect_eq(await _ask(patient, SLOW_FRAME_MS), {"ok": true}, "by frames it gets its answer")


func test_silent_server_is_noticed() -> void:
	_answers = false
	var patient := PatientHttpAdapter.new()
	patient.limit_sec = LIMIT
	var start := Time.get_ticks_msec()
	var answer: Variant = await _ask(patient, 10)
	_answers = true
	expect(answer is NakamaException and answer.cancelled, "the request ends by itself")
	var took := (Time.get_ticks_msec() - start) / 1000.0
	expect(took >= LIMIT * 0.8 and took < LIMIT * 4.0, "in about the limit: %.1f s" % took)


## The answer of one request while every frame lasts `frame_ms`.
func _ask(adapter: NakamaHTTPAdapter, frame_ms: int) -> Variant:
	_server = TCPServer.new()
	_server.listen(0, "127.0.0.1")
	adapter.use_threads = false
	adapter.auto_retry_count = 1
	tree.root.add_child(adapter)
	var got: Array = []
	var ask := func() -> void:
		got.append(await adapter.send_async("GET", "http://127.0.0.1:%d/" % _server.get_local_port(), {}, PackedByteArray()))
	ask.call()
	for i in 1000:
		if not got.is_empty():
			break
		OS.delay_msec(frame_ms)
		_serve()
		await tree.process_frame
	adapter.queue_free()
	_peers.clear()
	_server.stop()
	return got[0] if not got.is_empty() else null


func _serve() -> void:
	if _server.is_connection_available():
		_peers.append(_server.take_connection())
	for peer in _peers:
		peer.poll()
		if _answers and peer.get_available_bytes() > 0:
			peer.get_data(peer.get_available_bytes())
			var body := "{\"ok\":true}"
			peer.put_data(("HTTP/1.1 200 OK\r\nContent-Length: %d\r\nConnection: close\r\n\r\n%s" % [body.length(), body]).to_utf8_buffer())
