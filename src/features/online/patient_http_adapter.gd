class_name PatientHttpAdapter
extends NakamaHTTPAdapter

## Requests of the game to its server with a fair time limit. An `HTTPRequest` moves one step per frame, while its own
## timeout runs by the clock: when the game starts slowly (pictures are unpacked, a weak phone), the time was over
## before the request had even left. Here a long frame counts only as `LONGEST_STEP`, so a request always gets enough
## frames, and a server that does not answer is still noticed.

## The most one frame takes from the limit, seconds.
const LONGEST_STEP := 0.25

## Limit of a request at a normal frame rate, seconds.
var limit_sec: float = 6.0
var _spent: Dictionary = {}


func send_async(p_method: String, p_uri: String, p_headers: Dictionary, p_body: PackedByteArray) -> Variant:
	timeout = 0
	return await super.send_async(p_method, p_uri, p_headers, p_body)


func _process(delta: float) -> void:
	for token: int in _spent.keys():
		if not _pending.has(token):
			_spent.erase(token)
	for token: int in _pending.keys():
		_spent[token] = _spent.get(token, 0.0) + minf(delta, LONGEST_STEP)
		if _spent[token] > limit_sec and not _pending[token].cancelled:
			cancel_request(token)
