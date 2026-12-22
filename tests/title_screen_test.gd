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
	_check(root.get_node("/root/CursorManager").is_cursor_visible(),
			"title: cursor is visible in the menu")
	var start := title.get_node("%Start") as Button
	var controls_button := title.get_node("%Controls") as Button
	var controls := title.get_node("%ControlsPanel") as Control
	_check(title.start_scene != null and title.start_scene.resource_path == FIRST_ROOM,
			"title: Start leads to the first room")
	_check(start.has_focus(), "title: Start takes the focus")
	_check(start.mouse_filter == Control.MOUSE_FILTER_STOP,
			"title: Start accepts mouse input")
	_check(start.get_theme_stylebox(&"focus") == start.get_theme_stylebox(&"hover"),
			"title: keyboard focus matches the mouse-hover style")
	_check(not controls.visible, "title: the controls screen starts hidden")

	var motion := InputEventMouseMotion.new()
	motion.position = start.get_global_rect().get_center()
	root.push_input(motion, true)
	await process_frame
	_check(title.get_viewport().gui_get_focus_owner() == null,
			"title: mouse movement clears keyboard focus")
	_press(KEY_DOWN)
	_check(not root.get_node("/root/CursorManager").is_cursor_visible(),
			"title: keyboard navigation hides the cursor")
	_check(controls_button.has_focus(), "title: arrows move focus down the menu")
	await _click(controls_button)
	await _frames(2)
	_check(title.get_viewport().gui_get_focus_owner() == null,
			"title: mouse activation releases keyboard focus")
	_check(controls.visible, "title: Controls opens the controls screen")
	_check(not title.get_node("%Center").visible, "title: the menu hides behind the controls screen")
	_press(KEY_ESCAPE)
	await _frames(2)
	_check(not controls.visible and controls_button.has_focus(),
			"title: closing the controls screen returns to the menu")
	_check(title.get_node("%Center").visible, "title: the menu comes back")

	var quit := title.get_node("%Quit") as Button
	_press(KEY_DOWN)
	_press(KEY_DOWN)
	_check(quit.has_focus(), "title: arrows navigate after mouse interaction")
	_press(KEY_UP)
	_press(KEY_UP)
	_check(controls_button.has_focus(), "title: arrows return after mouse interaction")
	_press(KEY_TAB)
	_press(KEY_TAB)
	_check(quit.has_focus(), "title: Tab moves the focus down the menu")
	_press(KEY_TAB)
	_check(start.has_focus(), "title: Tab wraps back to Start")
	for i in 3:
		_press(KEY_TAB)
	var quit_motion := InputEventMouseMotion.new()
	quit_motion.position = quit.get_global_rect().get_center()
	root.push_input(quit_motion, true)
	await process_frame
	_press(KEY_DOWN)
	_check(controls_button.has_focus(), "title: mouse movement resets arrow focus to Start")

	await _click(start)
	await _frames(4)
	var room := current_scene as TestLevel
	_check(room != null and room.hud is GameHUD, "title: Start loads the first room with its HUD")
	if room != null:
		_check(not root.get_node("/root/CursorManager").is_cursor_visible(),
				"title: cursor is hidden during gameplay")
		room.player.facing_direction = -1
		Input.action_press(&"MoveRight")
		for i in 2:
			await physics_frame
		Input.action_release(&"MoveRight")
		_check(room.player.facing_direction == 1, "title: gameplay keyboard input works after mouse-start")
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
	await process_frame
	click.pressed = false
	root.push_input(click, true)


func _frames(count: int) -> void:
	for i in count:
		await process_frame


func _check(ok: bool, description: String) -> void:
	if not ok:
		failures += 1
	print(("  ok   " if ok else "  FAIL ") + description)
