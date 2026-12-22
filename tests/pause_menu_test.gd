## Esc pauses and resumes through the menu, the menu stays out of the shop's way,
## and nothing ever leaves the tree paused.
## Run: godot --headless --path . -s res://tests/pause_menu_test.gd
extends SceneTree

const ROOM := preload("res://scenes/levels/progression_room_01.tscn")

var failures: int = 0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var room := ROOM.instantiate() as TestLevel
	root.add_child(room)
	await _frames(3)
	var hud := room.hud
	var menu := hud.get_node("%PauseMenu") as PauseMenu
	var player := room.player
	_check(menu != null and not menu.visible and not paused, "pause: starts closed and unpaused")
	var resume := menu.get_node("%Resume") as Button
	_check(resume.get_theme_stylebox(&"focus") == resume.get_theme_stylebox(&"hover"),
			"pause: keyboard focus matches the mouse-hover style")

	_press(KEY_ESCAPE)
	await _frames(1)
	_check(paused and menu.visible and menu.get_node("%Resume").has_focus(),
			"pause: Esc pauses with Resume focused")
	_check(not hud.get_node("%StatusPanel").visible and not hud.get_node("%TitleCard").visible,
			"pause: hides the gameplay HUD while paused")
	_check(not root.get_node("/root/CursorManager").is_cursor_visible(),
			"pause: keyboard-opened menu keeps the cursor hidden")
	_press(KEY_ESCAPE)
	await _frames(1)
	_check(not paused and not menu.visible, "pause: Esc again resumes")
	_check(hud.get_node("%StatusPanel").visible,
			"pause: restores the gameplay HUD on resume")

	await _open(menu)
	await _click(menu.get_node("%Resume") as Button)
	await _frames(1)
	_check(room.get_viewport().gui_get_focus_owner() == null,
			"pause: mouse activation releases keyboard focus")
	_check(not paused and not menu.visible, "pause: mouse clicks activate Resume")

	await _open(menu)
	_press(KEY_DOWN)
	_check(menu.get_node("%Restart").has_focus(), "pause: arrows move focus down the menu")
	_press(KEY_DOWN)
	_check(menu.get_node("%Controls").has_focus(), "pause: arrows reach Controls")
	_press(KEY_ENTER)
	await _frames(1)
	_check(paused and menu.get_node("%ControlsPanel").visible and not menu.get_node("%Center").visible,
			"pause: Controls shows the controls screen over the paused game")
	_press(KEY_ESCAPE)
	await _frames(1)
	_check(paused and menu.visible and not menu.get_node("%ControlsPanel").visible
			and menu.get_node("%Controls").has_focus(),
			"pause: Esc steps back from the controls to the menu, still paused")

	player.global_position += Vector2(200, 0)
	player.credits = 0
	await _click(menu.get_node("%Restart") as Button)
	await _frames(3)
	_check(not paused and not menu.visible, "pause: Restart Room closes the menu")
	_check(player.global_position.distance_to(room.spawn_point.global_position) < 1.0,
			"pause: Restart Room puts the player back at the spawn")
	_check(player.credits == room._entry_credits, "pause: Restart Room restores the entry credits")

	var shop := room.find_child("ShopUI", true, false)
	player.global_position = (room.get_node("Merchant") as Node2D).global_position
	for i in 4:
		await physics_frame
	_press(KEY_F)
	await _frames(2)
	_check(paused and shop.get_node("Overlay").visible and not menu.visible, "pause: the shop opens as before")
	_check(not hud.get_node("%StatusPanel").visible,
			"pause: hides the gameplay HUD while the shop is open")
	_press(KEY_ESCAPE)
	await _frames(2)
	_check(not paused and not menu.visible and not shop.get_node("Overlay").visible,
			"pause: Esc closes the shop instead of opening the menu")
	_check(hud.get_node("%StatusPanel").visible,
			"pause: restores the gameplay HUD when the shop closes")

	await _open(menu)
	_check(menu.get_node("%Resume").has_focus(), "pause: reopening focuses Resume")
	_press(KEY_DOWN)
	_check(menu.get_node("%Restart").has_focus(), "pause: first Down focuses Restart")
	_press(KEY_DOWN)
	_check(menu.get_node("%Controls").has_focus(), "pause: second Down focuses Controls")
	_press(KEY_DOWN)
	_press(KEY_DOWN)
	_check(menu.get_node("%Quit").has_focus(), "pause: arrows navigate to Quit")
	var motion := InputEventMouseMotion.new()
	motion.position = (menu.get_node("%Quit") as Button).get_global_rect().get_center()
	root.push_input(motion, true)
	await process_frame
	_check(room.get_viewport().gui_get_focus_owner() == null,
			"pause: mouse movement clears keyboard focus")
	_check(root.get_node("/root/CursorManager").is_cursor_visible(),
			"pause: mouse movement shows the cursor")
	_press(KEY_DOWN)
	_check(not root.get_node("/root/CursorManager").is_cursor_visible(),
			"pause: keyboard navigation hides the cursor")
	_check(menu.get_node("%Restart").has_focus(), "pause: mouse movement resets arrow focus to Resume")
	_press(KEY_DOWN)
	_press(KEY_DOWN)
	_press(KEY_DOWN)
	_press(KEY_ENTER)
	await _frames(4)
	_check(not paused and not menu.visible and current_scene is TitleScreen,
			"pause: Quit to Title loads the title screen unpaused")
	room.free()
	if current_scene != null:
		current_scene.free()
	await _frames(1)

	var second := ROOM.instantiate() as TestLevel
	root.add_child(second)
	await _frames(3)
	_press(KEY_ESCAPE)
	await _frames(1)
	_check(paused, "pause: the second room pauses too")
	second.free()
	await _frames(1)
	_check(not paused, "pause: freeing the room while paused unpauses the tree")
	print("pause_menu_test: %s (%d failure(s))" % ["FAIL" if failures else "OK", failures])
	quit(1 if failures else 0)


func _open(menu: PauseMenu) -> void:
	_press(KEY_ESCAPE)
	await _frames(1)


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
