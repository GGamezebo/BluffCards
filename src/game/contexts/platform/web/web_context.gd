class_name WEBContext
extends PlatformContext

## Web build (Яндекс Игры / VK Play / Telegram Mini App later): their SDKs live only here.


## Native browser inputs over the game's text fields (phone keyboards type nothing into the canvas).
var _text_fields := WebTextFields.new()


func _enter() -> void:
	var browser := JavaScriptBridge.get_interface("window")
	if browser:
		ClubBust.web_root = str(JavaScriptBridge.create_object("URL", "./", browser.location.href).href)
	if platform_caps != null:
		platform_caps.platform = "web"
		platform_caps.share_sheet = false
	if DisplayServer.is_touchscreen_available():
		_text_fields.start(Engine.get_main_loop() as SceneTree)
		feed_tilt(WebTilt.new())
	else:
		feed_tilt(PointerTilt.new())


func deinit() -> void:
	ClubBust.web_root = ""
	_text_fields.stop()
	super.deinit()
