class_name PlatformContext
extends HfsmBoundEntity

## Base for platform HFSM contexts (App/Platform/...). Platform code lives only here;
## the game reads the result through shared Resources (`PlatformCaps`, `Tilt`) and RootEvents.
## A shared state (Web, Mobile, Desktop) does what its platforms have in common and opens one branch inside.

var data: Dictionary = {}
var platform_caps: PlatformCaps = null
var root_events: RootEvents = null
## Live lean of the device, fed by the branch's own `TiltSource`.
var tilt: Tilt = null
var _tilt_source: TiltSource = null


func _init(p_data: Dictionary = {}) -> void:
	data = p_data
	platform_caps = data.get("platform_caps") as PlatformCaps
	root_events = data.get("root_events") as RootEvents
	tilt = data.get("tilt") as Tilt


## The HFSM is bound only after `_init`, so `add_event` works from `_enter` on.
func sync_hfsm(hfsm: HFSM) -> void:
	super.sync_hfsm(hfsm)
	_enter()


func _enter() -> void:
	pass


func deinit() -> void:
	if _tilt_source != null:
		_tilt_source.stop()
	super.deinit()


func feed_tilt(source: TiltSource) -> void:
	_tilt_source = source
	_tilt_source.start(Engine.get_main_loop() as SceneTree, tilt)


## Opens the branch of the first feature this build has: {feature: event}. No match → `fallback` ("" = no branch).
func open_branch(branches: Dictionary, fallback: String = "") -> void:
	for feature: String in branches:
		if has_feature(feature):
			open_child(branches[feature])
			return
	if not fallback.is_empty():
		open_child(fallback)


## `data.features` stands in for the features of the build in tests.
func has_feature(feature: String) -> bool:
	return feature in data.features if data.has("features") else OS.has_feature(feature)


func open_child(event_name: String, extra: Dictionary = {}) -> void:
	add_event(event_name, data.merged(extra))


func set_platform(platform: String, store: String = "") -> void:
	if platform_caps != null:
		platform_caps.platform = platform
		platform_caps.store = store
		platform_caps.share_sheet = false


func set_store(store: String) -> void:
	if platform_caps != null:
		platform_caps.store = store
