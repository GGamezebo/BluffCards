class_name WebContext
extends PlatformContext

## What every web build has in common: portraits and the late content beside the page, native text fields on
## touch screens, the lean. The site or the store around the game is picked inside.

const BRANCHES := {
	"itch": "ev.open_itch",
	"yandex": "ev.open_yandex",
	"vk": "ev.open_vk",
	"telegram": "ev.open_telegram",
}

## Native browser inputs over the game's text fields (phone keyboards type nothing into the canvas).
var _text_fields := WebTextFields.new()
## Content the game starts without (`addons/platform_export`): kept from the last visit, or fetched once the player
## has something to do.
var _late := LatePack.new()
var _page_url := ""


func _enter() -> void:
	set_platform("web")
	var browser := JavaScriptBridge.get_interface("window")
	if browser:
		_page_url = str(JavaScriptBridge.create_object("URL", "./", browser.location.href).href)
		ClubBust.web_root = _page_url
		_late.open(Engine.get_main_loop() as SceneTree, _page_url, root_events)
	if DisplayServer.is_touchscreen_available():
		_text_fields.start(Engine.get_main_loop() as SceneTree)
		feed_tilt(WebTilt.new())
	else:
		feed_tilt(PointerTilt.new())
	open_branch(BRANCHES, "ev.open_site")


func on_event(event_name: String, _data: Dictionary) -> void:
	if event_name in WebStoreContext.PLAYABLE:
		_late.fetch()


func deinit() -> void:
	ClubBust.web_root = ""
	_text_fields.stop()
	_late.stop()
	super.deinit()
