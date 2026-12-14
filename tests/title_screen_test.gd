## The title screen is the main scene, its Start button loads the first room, and its controls screen opens and closes.
## Run: godot --headless --path . -s res://tests/title_screen_test.gd
extends SceneTree

const TITLE_PATH := "res://scenes/ui/title_screen.tscn"
const FIRST_ROOM := "res://scenes/levels/progression_room_01.tscn"

var failures: int = 0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	_check(ProjectSettings.get_setting("application/run/main_scene", "") == TITLE_PATH,
			"title: is the main scene")
	var title := (load(TITLE_PATH) as PackedScene).instantiate() as TitleScreen
	root.add_child(title)
	await _frames(2)
	var start := title.get_node("%Start") as Button
	var controls_button := title.get_node("%Controls") as Button
	var controls := title.get_node("%ControlsPanel") as Control
	_check(title.start_scene != null and title.start_scene.resource_path == FIRST_ROOM,
			"title: Start leads to the first room")
	_check(start.has_focus(), "title: Start takes the focus")
	_check(not controls.visible, "title: the controls screen starts hidden")

	await _click(controls_button)
	await _frames(2)
	_check(controls.visible and controls.get_node("%Back").has_focus(),
			"title: Controls opens the controls screen")
	_check(not title.get_node("%Center").visible, "title: the menu hides behind the controls screen")
	_press(KEY_ESCAPE)
	await _frames(2)
	_check(not controls.visible and controls_button.has_focus(),
			"title: closing the controls screen returns to the menu")
	_check(title.get_node("%Center").visible, "title: the menu comes back")

	var quit := title.get_node("%Quit") as Button
	_press(KEY_TAB)
	_check(quit.has_focus(), "title: Tab moves the focus down the menu")
	_press(KEY_TAB)
	_check(start.has_focus(), "title: Tab wraps back to Start")

	await _click(start)
	await _frames(4)
	var room := current_scene as TestLevel
	_check(room != null and room.hud is GameHUD, "title: Start loads the first room with its HUD")
	if room != null:
		room.free()
	title.free()
	print("title_screen_test: %s (%d failure(s))" % ["FAIL" if failures else "OK", failures])
	quit(1 if failures else 0)


func _press(code: Key) -> void:
	for pressed in [true, false]:
		var key := InputEventKey.new()
		key.pressed = pressed
		key.keycode = code
		key.physical_keycode = code
		root.push_input(key)


func _click(button: Button) -> void:
	await process_frame
	await process_frame
	var click := InputEventMouseButton.new()
	click.position = button.get_global_rect().get_center()
	click.button_index = MOUSE_BUTTON_LEFT
	click.pressed = true
	root.push_input(click, true)
	click.pressed = false
	root.push_input(click, true)


func _frames(count: int) -> void:
	for i in count:
		await process_frame


func _check(ok: bool, description: String) -> void:
	if not ok:
		failures += 1
	print(("  ok   " if ok else "  FAIL ") + description)
