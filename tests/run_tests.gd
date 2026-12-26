extends SceneTree
## Runs the tests without a window:
##   godot --headless --fixed-fps 60 -s tests/run_tests.gd                 every suite
##   godot --headless --fixed-fps 60 -s tests/run_tests.gd -- tricks save  only these
## Suites do not depend on each other, so several processes can share the work. Exit code 1 if anything failed.

## A script error ends a test early without failing a check, so each one counts as a failure.
class Errors extends Logger:
	var found: Array[String] = []
	var _lock := Mutex.new()  # threads report here too

	func _log_error(_function: String, file: String, line: int, code: String, rationale: String, _notify: bool, type: int, _traces: Array[ScriptBacktrace]) -> void:
		if type == ERROR_TYPE_SCRIPT:
			_lock.lock()
			found.append("script error: %s (%s:%d)" % [rationale if rationale else code, file, line])
			_lock.unlock()


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	await process_frame
	var folder := "user://test-%d" % OS.get_process_id()  # never touch a real career
	DirAccess.make_dir_recursive_absolute(folder)
	root.get_node("Progress").path = folder + "/progress.json"
	root.get_node("Settings").path = folder + "/settings.json"
	root.get_node("Progress").reset()
	var errors := Errors.new()
	OS.add_logger(errors)
	var wanted := OS.get_cmdline_user_args()
	var checks := 0
	var failed := 0
	for file in DirAccess.get_files_at("res://tests"):
		var name := file.trim_prefix("test_").trim_suffix(".gd")
		if not file.begins_with("test_") or not file.ends_with(".gd") or file == "test_case.gd" or not wanted.is_empty() and not name in wanted:
			continue
		var script: GDScript = load("res://tests/" + file)
		if script == null or not script.can_instantiate():
			failed += 1
			print("FAIL  %s does not load" % name)
			continue
		for m in script.get_script_method_list():
			if not m.name.begins_with("test_"):
				continue
			var suite: Node = script.new()
			root.add_child(suite)
			var before := Time.get_ticks_msec()
			errors.found.clear()
			await suite.call(m.name)
			suite.failures.append_array(errors.found)
			checks += suite.checks
			failed += suite.failures.size()
			print("%s  %s.%s (%d checks, %.1f s)" % ["ok  " if suite.failures.is_empty() else "FAIL", name, m.name.trim_prefix("test_"), suite.checks, (Time.get_ticks_msec() - before) / 1000.0])
			for f: String in suite.failures:
				print("      - " + f)
			paused = false
			suite.queue_free()
			await process_frame
	for f in DirAccess.get_files_at(folder):
		DirAccess.remove_absolute(folder + "/" + f)
	DirAccess.remove_absolute(folder)
	print("%d checks, %d failed" % [checks, failed])
	quit(1 if failed or checks == 0 else 0)
