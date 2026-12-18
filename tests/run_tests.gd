extends SceneTree
## Headless test runner.
## Usage: godot --headless --path . --script tests/run_tests.gd
## Add tests as methods named `test_*` (no arguments, may `await`). Exit code 0 = all passed.

const MAIN_SCENE: String = "res://scenes/main.tscn"

var _failed_in_test: int = 0
var _passed: int = 0
var _failed: int = 0


func _init() -> void:
	_run()


func _run() -> void:
	var names: Array[String] = []
	for method: Dictionary in get_script().get_script_method_list():
		var method_name: String = method["name"]
		if method_name.begins_with("test_"):
			names.append(method_name)
	names.sort()

	print("== tests (%d) ==" % names.size())
	for test_name: String in names:
		_failed_in_test = 0
		await call(test_name)
		if _failed_in_test == 0:
			_passed += 1
			print("[PASS] %s" % test_name)
		else:
			_failed += 1
			print("[FAIL] %s" % test_name)

	print("== %d passed, %d failed ==" % [_passed, _failed])
	quit(0 if _failed == 0 and names.size() > 0 else 1)


func check_true(condition: bool, message: String = "") -> void:
	if not condition:
		_failed_in_test += 1
		printerr("  check_true failed: %s" % message)


func check_eq(actual: Variant, expected: Variant, message: String = "") -> void:
	if actual != expected:
		_failed_in_test += 1
		printerr("  check_eq failed: %s (expected %s, got %s)" % [message, expected, actual])


func check_not_null(value: Variant, message: String = "") -> void:
	if value == null:
		_failed_in_test += 1
		printerr("  check_not_null failed: %s" % message)


# --- Example tests: replace with your project's tests ---


func test_main_scene_instantiates() -> void:
	var scene: PackedScene = load(MAIN_SCENE)
	check_not_null(scene, "main scene loads")
	if scene == null:
		return
	var node: Node = scene.instantiate()
	check_not_null(node, "main scene instantiates")
	if node != null:
		check_eq(node.greeting(), "Godot 4.8 CI ok", "greeting")
		node.free()


func test_greeting_is_not_empty() -> void:
	var main: Node = load(MAIN_SCENE).instantiate()
	check_true(main.greeting().length() > 0, "greeting is not empty")
	main.free()
