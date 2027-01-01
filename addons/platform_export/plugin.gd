@tool
extends EditorPlugin

## Registers the exporters of BluffCards. Each works only on the builds of its own platforms.

const EXPORTERS := [
	preload("web_exporter.gd"),
	preload("mobile_exporter.gd"),
	preload("desktop_exporter.gd"),
]

var _exporters: Array[EditorExportPlugin] = []


func _enter_tree() -> void:
	for script: GDScript in EXPORTERS:
		var exporter: EditorExportPlugin = script.new()
		_exporters.append(exporter)
		add_export_plugin(exporter)


func _exit_tree() -> void:
	for exporter in _exporters:
		remove_export_plugin(exporter)
	_exporters.clear()
