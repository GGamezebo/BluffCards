class_name OnlineClient
extends RefCounted

## Thin wrapper over the Nakama client: silent guest sign-in by device id, JSON RPCs, the socket.
## `nakama_node` is the addon's `Nakama.gd` placed in the scene (no autoload).

const DEVICE_ID_PATH := "user://device_id%s.txt"

var nakama: NakamaClient
var session: NakamaSession
var last_error: String = ""
var _nakama_node: Node
var _profile: String = ""


func setup(nakama_node: Node, config: OnlineConfig) -> void:
	_nakama_node = nakama_node
	_profile = config.profile
	nakama_node.logger._level = NakamaLogger.LOG_LEVEL.WARNING
	var adapter := PatientHttpAdapter.new()
	adapter.name = "HttpAdapter"
	adapter.logger = nakama_node.logger
	adapter.limit_sec = config.timeout_sec
	nakama_node.add_child(adapter)
	nakama = NakamaClient.new(adapter, config.server_key, config.scheme(), config.host, config.port, config.timeout_sec)
	nakama.auto_retry_count = 1


func is_signed_in() -> bool:
	return session != null and session.valid and not session.is_expired()


func sign_in_async() -> bool:
	if is_signed_in():
		return true
	var result: NakamaSession = await nakama.authenticate_device_async(device_id(_profile), null, true)
	if result == null or result.is_exception():
		last_error = _error_of(result)
		session = null
		return false
	session = result
	return true


func create_socket() -> NakamaSocket:
	return _nakama_node.create_socket_from(nakama)


## Parsed JSON object; on failure {"error": code} with `last_error` filled.
func rpc_async(rpc_id: String, payload: Dictionary = {}) -> Dictionary:
	if not is_signed_in():
		last_error = "not signed in"
		return {"error": "offline"}
	var result = await nakama.rpc_async(session, rpc_id, JSON.stringify(payload))
	if result == null or result.is_exception():
		last_error = _error_of(result)
		return {"error": "offline"}
	var parsed: Variant = JSON.parse_string(str(result.payload)) if result.payload != null else null
	if parsed is Dictionary:
		return parsed
	last_error = "bad payload"
	return {"error": "bad_payload"}


static func _error_of(result: NakamaAsyncResult) -> String:
	if result == null:
		return "no response"
	return "timeout" if result.was_cancelled() else str(result.get_exception().message)


## Forget the device id (account deleted): the next launch starts a new guest.
func forget_device() -> void:
	var path := DEVICE_ID_PATH % ("" if _profile.is_empty() else "_" + _profile)
	if FileAccess.file_exists(path):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	session = null


static func device_id(profile: String) -> String:
	var path := DEVICE_ID_PATH % ("" if profile.is_empty() else "_" + profile)
	if FileAccess.file_exists(path):
		var existing := FileAccess.get_file_as_string(path).strip_edges()
		if existing.length() >= 16:
			return existing
	var id := "bc_" + Crypto.new().generate_random_bytes(16).hex_encode()
	var file := FileAccess.open(path, FileAccess.WRITE)
	if file != null:
		file.store_string(id)
	return id
