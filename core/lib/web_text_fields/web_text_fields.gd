class_name WebTextFields
extends RefCounted

## Native text entry for `LineEdit`s in a web build on touch screens.
## A mobile browser opens its keyboard only for a real DOM input focused by the user's own tap, and
## Godot's canvas gets no IME text (predictive keyboards, Cyrillic). So every visible, editable
## `LineEdit` gets an invisible `<input>` laid exactly over it: the tap lands on the input, the system
## keyboard opens, and what is typed is mirrored into the `LineEdit` (`text_changed`, Enter →
## `text_submitted`). Text set by code is copied back. The `LineEdit` itself never keeps Godot focus:
## focused, it would turn on Godot's own web IME, which keeps pulling browser focus to a hidden helper.
## Works only where `JavaScriptBridge` exists.
## Usage: `var fields := WebTextFields.new(); fields.start(tree)`; `stop()` removes the inputs.

const CSS_CLASS := "godot-text-field"
const STYLE := "position:fixed;margin:0;padding:0;border:0;outline:none;opacity:0;background:transparent;font-size:16px;z-index:10;display:none;"

var _tree: SceneTree = null
var _fields: Dictionary = {}  # LineEdit → _Field
var _document: JavaScriptObject = null
var _canvas: JavaScriptObject = null


func start(tree: SceneTree) -> void:
	if not OS.has_feature("web") or _tree != null:
		return
	_tree = tree
	_document = JavaScriptBridge.get_interface("document")
	_canvas = _document.querySelector("canvas")
	tree.node_added.connect(_on_node_added)
	tree.process_frame.connect(_sync)
	for edit in tree.root.find_children("*", "LineEdit", true, false):
		_on_node_added(edit)


func stop() -> void:
	if _tree == null:
		return
	_tree.node_added.disconnect(_on_node_added)
	_tree.process_frame.disconnect(_sync)
	for edit: LineEdit in _fields.keys():
		_remove(edit)
	_tree = null


func _on_node_added(node: Node) -> void:
	if node is LineEdit and not _fields.has(node):
		var edit := node as LineEdit
		_fields[edit] = _Field.new(edit, _document)
		edit.tree_exiting.connect(_remove.bind(edit), CONNECT_ONE_SHOT)


func _remove(edit: LineEdit) -> void:
	var field: _Field = _fields.get(edit)
	if field != null:
		field.dispose()
		_fields.erase(edit)


func _sync() -> void:
	var canvas_box: JavaScriptObject = _canvas.getBoundingClientRect()
	var canvas_px := Vector2(float(_canvas.width), float(_canvas.height))
	if canvas_px.x <= 0.0 or canvas_px.y <= 0.0:
		return
	var css_scale := Vector2(float(canvas_box.width) / canvas_px.x, float(canvas_box.height) / canvas_px.y)
	var css_origin := Vector2(float(canvas_box.left), float(canvas_box.top))
	for field: _Field in _fields.values():
		field.sync(css_origin, css_scale)


## One `LineEdit` and the DOM input over it.
class _Field:
	var edit: LineEdit
	var input: JavaScriptObject
	var _callbacks: Array[JavaScriptObject] = []
	var _shown_box := ""
	var _last_text := ""

	func _init(p_edit: LineEdit, document: JavaScriptObject) -> void:
		edit = p_edit
		input = document.createElement("input")
		input.type = "text"
		input.className = CSS_CLASS
		input.autocomplete = "off"
		input.setAttribute("style", STYLE)
		_listen("input", _on_input)
		_listen("keydown", _on_keydown)
		document.body.appendChild(input)

	func _listen(event: String, handler: Callable) -> void:
		var callback := JavaScriptBridge.create_callback(handler)
		_callbacks.append(callback)
		input.addEventListener(event, callback)

	func dispose() -> void:
		input.remove()
		_callbacks.clear()

	func sync(css_origin: Vector2, css_scale: Vector2) -> void:
		if edit.has_focus():
			edit.release_focus()
		var box := ""
		if edit.is_visible_in_tree() and edit.editable:
			var screen := edit.get_viewport().get_screen_transform() * edit.get_global_transform_with_canvas()
			var corner := css_origin + screen.origin * css_scale
			var extent := edit.size * screen.get_scale() * css_scale
			box = "display:block;left:%dpx;top:%dpx;width:%dpx;height:%dpx;" % [corner.x, corner.y, extent.x, extent.y]
		if box != _shown_box:
			_shown_box = box
			input.setAttribute("style", STYLE + box)
			input.maxLength = edit.max_length if edit.max_length > 0 else 524288
			if box == "":
				input.blur()
		if edit.text != _last_text:
			_last_text = edit.text
			input.value = edit.text

	func _on_input(_args: Array) -> void:
		var value := str(input.value)
		if value == edit.text:
			return
		edit.text = value
		edit.caret_column = value.length()
		_last_text = edit.text
		edit.text_changed.emit(edit.text)

	func _on_keydown(args: Array) -> void:
		var event: JavaScriptObject = args[0]
		if str(event.key) == "Enter":
			event.preventDefault()
			input.blur()
			edit.text_submitted.emit(edit.text)
