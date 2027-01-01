class_name BustPreload
extends HTTPRequest

## Downloads the illustrations of ClubBust before they are on screen, one at a time. Only the web has
## something to download; a failed one is left to the bust itself.

var _queue: Array[int] = []
var _loading := -1


func _ready() -> void:
	request_completed.connect(_received)


func want(ids: Array[int]) -> void:
	if ClubBust.web_root.is_empty():
		return
	for id in ids:
		if id != _loading and id not in _queue:
			_queue.append(id)
	_next()


func _next() -> void:
	while _loading < 0 and not _queue.is_empty():
		var id: int = _queue.pop_front()
		if ClubBust.needs_download(id) and request(ClubBust.url(id)) == OK:
			_loading = id


func _received(result: int, status: int, _headers: PackedStringArray, data: PackedByteArray) -> void:
	var id := _loading
	_loading = -1
	if result == RESULT_SUCCESS and status == 200:
		ClubBust.keep(id, data)
	_next()
