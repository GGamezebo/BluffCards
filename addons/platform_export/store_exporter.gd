@tool
extends EditorExportPlugin

## Base of the exporters: one per family of platforms, it works only on its own builds. Everything a build takes
## from the project instead of repeating it in every preset (version, page, packs) belongs here.


## Feature that names the family: web, mobile, pc.
func family() -> String:
	return ""


func is_mine(features: PackedStringArray) -> bool:
	return family() in features


static func version() -> String:
	return str(ProjectSettings.get_setting("application/config/version", "0.0.0"))


## 1.4.2 → 10402: stores want a number that only grows.
static func version_code() -> int:
	var parts := version().split(".")
	var code := 0
	for i in 3:
		code = code * 100 + (int(parts[i]) if i < parts.size() else 0)
	return maxi(1, code)
