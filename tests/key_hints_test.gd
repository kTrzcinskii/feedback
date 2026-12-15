## Key hints come from the InputMap and every action the UI names is bound.
## Run: godot --headless --path . -s res://tests/key_hints_test.gd
extends SceneTree

var failures: int = 0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	_check(KeyHints.key_names(&"Jump") == PackedStringArray(["Space"]), "hints: Jump reads Space")
	_check(KeyHints.key_names(&"MoveLeft") == PackedStringArray(["A", "Left"]),
			"hints: MoveLeft lists both keys in binding order")
	_check(KeyHints.key_names(&"Parry") == PackedStringArray(["E", "J", "Shift"]),
			"hints: Parry lists all three keys")
	_check(KeyHints.key_hint(&"Parry") == "E", "hints: the hint is the first bound key")
	_check(KeyHints.key_hint(&"Interact") == "F", "hints: Interact is bound to F")
	_check(KeyHints.key_hint(&"Pause") == "Escape", "hints: Pause is bound to Escape")
	_check(KeyHints.key_hint(&"ToggleDebugOverlay") == "F3", "hints: ToggleDebugOverlay is bound to F3")
	_check(not KeyHints.key_hint(&"ui_accept").is_empty(), "hints: built-in actions resolve too")
	_check(KeyHints.key_hint(&"NoSuchAction") == "" and KeyHints.key_names(&"NoSuchAction").is_empty(),
			"hints: an unknown action has no hint and raises no error")
	print("key_hints_test: %s (%d failure(s))" % ["FAIL" if failures else "OK", failures])
	quit(1 if failures else 0)


func _check(ok: bool, description: String) -> void:
	if not ok:
		failures += 1
	print(("  ok   " if ok else "  FAIL ") + description)
