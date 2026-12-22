## The accessibility screen toggles the attack warning rings, saves the choice, and works from both menus.
## Run: godot --headless --path . -s res://tests/accessibility_settings_test.gd
extends SceneTree

const TITLE := preload("res://scenes/ui/title_screen.tscn")
const ROOM := preload("res://scenes/levels/progression_room_01.tscn")

var failures: int = 0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	GameSettings.path = "user://accessibility_settings_test.cfg"
	DirAccess.remove_absolute(GameSettings.path)
	GameSettings.load_from_disk()
	_check(GameSettings.attack_warning_rings, "settings: rings are on when nothing is saved")

	var title := TITLE.instantiate() as TitleScreen
	root.add_child(title)
	await _frames(2)
	_press(KEY_DOWN)
	_press(KEY_DOWN)
	_press(KEY_ENTER)
	await _frames(1)
	var panel := title.get_node("%AccessibilityPanel") as AccessibilityPanel
	var rings := panel.get_node("%AttackRings") as Button
	_check(panel.visible and not title.get_node("%Center").visible and rings.has_focus() and rings.text == "On",
			"title: the keyboard opens accessibility on the ring option")
	_press(KEY_ENTER)
	_check(not GameSettings.attack_warning_rings and rings.text == "Off", "settings: toggling turns the rings off at once")
	GameSettings.attack_warning_rings = true
	GameSettings.load_from_disk()
	_check(not GameSettings.attack_warning_rings, "settings: the choice is saved")

	var motion := InputEventMouseMotion.new()
	motion.position = Vector2(5, 5)
	root.push_input(motion, true)
	await _frames(2)
	_press(KEY_DOWN)
	_check(rings.has_focus() or panel.get_node("%Back").has_focus(), "title: after the mouse, arrows return to the open panel")
	_press(KEY_ESCAPE)
	await _frames(1)
	_check(not panel.visible and title.get_node("%Accessibility").has_focus(), "title: Esc returns to the menu")
	title.free()

	var room := ROOM.instantiate() as TestLevel
	root.add_child(room)
	await _frames(3)
	var menu := room.hud.get_node("%PauseMenu") as PauseMenu
	panel = menu.get_node("%AccessibilityPanel")
	_press(KEY_ESCAPE)
	await _frames(1)
	(menu.get_node("%Accessibility") as Button).pressed.emit()
	_check(paused and panel.visible and panel.get_node("%AttackRings").text == "Off",
			"pause: accessibility opens over the paused game and shows the saved choice")
	_press(KEY_ENTER)
	_check(GameSettings.attack_warning_rings, "pause: the rings can be turned back on")
	_press(KEY_ESCAPE)
	await _frames(1)
	_check(paused and not panel.visible and menu.get_node("%Accessibility").has_focus(),
			"pause: Esc steps back to the menu, still paused")
	room.free()

	DirAccess.remove_absolute(GameSettings.path)
	print("accessibility_settings_test: %s (%d failure(s))" % ["FAIL" if failures else "OK", failures])
	quit(1 if failures else 0)


func _press(code: Key) -> void:
	for pressed in [true, false]:
		var key := InputEventKey.new()
		key.pressed = pressed
		key.keycode = code
		key.physical_keycode = code
		root.push_input(key)


func _frames(count: int) -> void:
	for i in count:
		await process_frame


func _check(ok: bool, description: String) -> void:
	if not ok:
		failures += 1
	print(("  ok   " if ok else "  FAIL ") + description)
