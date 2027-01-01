extends SceneTree

## Headless test runner:
##   godot --headless --path . --script res://tests/run_all.gd
## A subset: append `-- --only=table,hand_input`; each comma-separated part is a case-insensitive
## substring of `test_<file>.gd::test_<method>` (a file name or a method name both work).
## Exit code is non-zero when any test fails or `--only` matches nothing.

const CASES_DIR := "res://tests/cases"


func _initialize() -> void:
	_run()


func _run() -> void:
	# Let the SceneTree finish starting so scenes added to root are inside the tree.
	await process_frame
	# The cases read the texts of the source, whatever this computer speaks.
	TranslationServer.set_locale("ru")
	var filters := _only_filters()
	var total_checks := 0
	var total_tests := 0
	var failures: Array[String] = []

	var files := DirAccess.get_files_at(CASES_DIR)
	files.sort()
	for file_name in files:
		if not file_name.begins_with("test_") or not file_name.ends_with(".gd"):
			continue
		var script := load("%s/%s" % [CASES_DIR, file_name]) as GDScript
		if script == null or not script.can_instantiate():
			failures.append("%s: failed to load" % file_name)
			continue
		var methods: Array[String] = []
		for method in script.get_script_method_list():
			var method_name: String = method["name"]
			if method_name.begins_with("test_") and _selected("%s::%s" % [file_name, method_name], filters):
				methods.append(method_name)
		if methods.is_empty():
			continue
		var case: TestCase = script.new()
		case.tree = self
		for method_name in methods:
			case.begin("%s::%s" % [file_name, method_name])
			await case.call(method_name)
		total_tests += methods.size()
		total_checks += case.checks
		failures.append_array(case.failures)
		print("[tests] %s — %d checks" % [file_name, case.checks])

	if not filters.is_empty() and total_tests == 0:
		failures.append("--only=%s matched no test" % ",".join(filters))
	for f in failures:
		printerr("[FAIL] ", f)
	print("[tests] %d tests, %d checks, %d failures" % [total_tests, total_checks, failures.size()])
	# The audio thread lets go of the sounds of the last closed scene a little later.
	await create_timer(0.3).timeout
	quit(1 if failures.size() > 0 else 0)


## Lowercase parts of `--only=a,b` from the user args after `--`; empty = run everything.
func _only_filters() -> PackedStringArray:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--only="):
			return arg.trim_prefix("--only=").to_lower().split(",", false)
	return PackedStringArray()


func _selected(test_id: String, filters: PackedStringArray) -> bool:
	if filters.is_empty():
		return true
	var id := test_id.to_lower()
	for f in filters:
		if id.contains(f):
			return true
	return false
