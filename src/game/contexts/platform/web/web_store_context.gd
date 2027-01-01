class_name WebStoreContext
extends PlatformContext

## Base of a web store with an SDK. The SDK itself is on the page (`platforms/web/<store>.html`) and answers
## as `window.bcStore`: `ready()` = the game can be played, `onPause(paused)` = set here, called by the store
## (an advert, a hidden tab). An online game cannot stop, so a pause only silences it.

## The first screens the player can act on.
const PLAYABLE := ["ev.open_menu", "ev.start_lesson"]

var _bridge: JavaScriptObject = null
var _on_pause: JavaScriptObject = null
var _ready_sent := false


func _enter() -> void:
	set_store(store_name())
	_bridge = JavaScriptBridge.get_interface("bcStore") if OS.has_feature("web") else null
	if _bridge == null:
		return
	_on_pause = JavaScriptBridge.create_callback(func(args: Array) -> void: pause(bool(args[0])))
	_bridge.onPause = _on_pause


func store_name() -> String:
	return ""


func on_event(event_name: String, _data: Dictionary) -> void:
	if _ready_sent or event_name not in PLAYABLE:
		return
	_ready_sent = true
	if _bridge != null:
		_bridge.ready()


func pause(paused: bool) -> void:
	AudioServer.set_bus_mute(0, paused)


func deinit() -> void:
	if _bridge != null:
		_bridge.onPause = null
	_bridge = null
	pause(false)
	super.deinit()
