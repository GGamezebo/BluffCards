@tool
extends "store_exporter.gd"

## Windows builds: name and version in the properties of the exe.


func _get_name() -> String:
	return "BluffCardsDesktop"


func family() -> String:
	return "pc"


func _supports_platform(platform: EditorExportPlatform) -> bool:
	return platform is EditorExportPlatformWindows


func _get_export_options_overrides(_platform: EditorExportPlatform) -> Dictionary:
	var title := str(ProjectSettings.get_setting("application/config/name"))
	return {
		"application/file_version": version() + ".0",
		"application/product_version": version() + ".0",
		"application/product_name": title,
		"application/file_description": title,
	}
