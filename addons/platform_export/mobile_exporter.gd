@tool
extends "store_exporter.gd"

## Android and iOS builds: the version of the project.


func _get_name() -> String:
	return "BluffCardsMobile"


func family() -> String:
	return "mobile"


func _supports_platform(platform: EditorExportPlatform) -> bool:
	return platform is EditorExportPlatformAndroid or platform is EditorExportPlatformIOS


func _get_export_options_overrides(platform: EditorExportPlatform) -> Dictionary:
	if platform is EditorExportPlatformAndroid:
		return {"version/name": version(), "version/code": version_code()}
	return {"application/short_version": version(), "application/version": str(version_code())}
