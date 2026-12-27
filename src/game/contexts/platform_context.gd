class_name PlatformContext
extends HfsmBoundEntity

## Base for platform HFSM contexts (App/Platform/...). Platform code lives only here;
## the game reads the result through shared Resources (`PlatformCaps`, `Tilt`) and RootEvents.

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
	if platform_caps != null:
		platform_caps.dev_build = OS.is_debug_build() or OS.has_feature("dev")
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


func open_child(event_name: String, extra: Dictionary = {}) -> void:
	add_event(event_name, data.merged(extra))
