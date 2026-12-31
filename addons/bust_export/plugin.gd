@tool
extends EditorPlugin

class BustExport extends EditorExportPlugin:
	func _get_name() -> String:
		return "WebPortraits"

	func _export_begin(features: PackedStringArray, _debug: bool, path: String, _flags: int) -> void:
		if not features.has("web"):
			return
		var ids := PackedStringArray()
		for file in DirAccess.get_files_at(ClubBust.DIRECTORY):
			if file.get_extension() != "webp" or not file.get_basename().is_valid_int():
				continue
			var id := int(file.get_basename())
			var source := ProjectSettings.globalize_path(ClubBust.DIRECTORY + str(id) + ".webp")
			var target := ProjectSettings.globalize_path(path.get_base_dir().path_join("bust-%d.webp" % id))
			if DirAccess.copy_absolute(source, target) != OK:
				push_error("Cannot export " + target)
			else:
				ids.append(str(id))
		add_file(ClubBust.INDEX, ",".join(ids).to_utf8_buffer(), false)


var _exporter := BustExport.new()


func _enter_tree() -> void:
	add_export_plugin(_exporter)


func _exit_tree() -> void:
	remove_export_plugin(_exporter)
