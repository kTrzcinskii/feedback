## The controls screen lists every binding from the InputMap and closes through Back or Escape.
## Run: godot --headless --path . -s res://tests/controls_panel_test.gd
extends SceneTree

const PANEL := preload("res://scenes/ui/controls_panel.tscn")

var failures: int = 0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var panel := PANEL.instantiate() as ControlsPanel
	root.add_child(panel)
	await _frames(2)
	var back := panel.get_node("%Back") as Button
	_check(back.focus_mode == Control.FOCUS_NONE, "controls: Back cannot take keyboard focus")
	_check(back.get_theme_stylebox(&"focus") == back.get_theme_stylebox(&"hover"),
			"controls: keyboard focus matches the mouse-hover style")
	var rows := panel.get_node("%Rows") as VBoxContainer
	_check(rows.get_child_count() == panel.ROWS.size(),
			"controls: only bound actions have rows (%d)" % rows.get_child_count())
	_check(not InputMap.has_action("Restart"), "controls: room reset is not an input action")
	_check(_label(rows.get_child(0)) == "Move / aim left" and _keys(rows.get_child(0)) == ["A", "Left"],
			"controls: moving left lists both keys")
	_check(_keys(rows.get_child(5)) == ["E", "J", "Shift"], "controls: parry lists every key")
	_check(_keys(rows.get_child(6)) == ["1", "2", "3"], "controls: consumables list the three slots")
	_check(_keys(rows.get_child(7)) == ["F"] and _keys(rows.get_child(8)) == ["Escape"],
			"controls: talking and pausing list their keys")
	var jump := rows.get_child(4)
	_check((jump.get_child(1).get_child(0) as PanelContainer).theme_type_variation == &"Keycap",
			"controls: keys are drawn as keycaps")

	InputMap.action_erase_events(&"Jump")
	panel._rebuild_rows()
	await _frames(1)
	_check(rows.get_child_count() == panel.ROWS.size() - 1 and _label(rows.get_child(4)) == "Parry",
			"controls: an unbound entry drops out")
	var space := InputEventKey.new()
	space.physical_keycode = KEY_SPACE
	InputMap.action_add_event(&"Jump", space)
	panel._rebuild_rows()
	await _frames(1)
	_check(rows.get_child_count() == panel.ROWS.size(),
			"controls: a rebound entry returns")

	panel.open()
	_check(panel.visible and not back.has_focus() and root.get_viewport().gui_get_focus_owner() == null,
			"controls: opening leaves keyboard focus clear")
	var closes := [0]
	panel.closed.connect(func() -> void: closes[0] += 1)
	_press(KEY_ESCAPE)
	await _frames(1)
	_check(not panel.visible and closes[0] == 1, "controls: Escape closes it")
	panel.open()
	await _click(panel.get_node("%Back") as Button)
	await _frames(1)
	_check(not panel.visible and closes[0] == 2, "controls: Back works with the mouse")
	panel.free()
	print("controls_panel_test: %s (%d failure(s))" % ["FAIL" if failures else "OK", failures])
	quit(1 if failures else 0)


func _label(row: Node) -> String:
	return (row.get_child(0) as Label).text


func _keys(row: Node) -> Array:
	var keys := PackedStringArray()
	for cap in row.get_child(1).get_children():
		keys.append((cap.get_child(0) as Label).text)
	return Array(keys)


func _press(code: Key) -> void:
	for pressed in [true, false]:
		var key := InputEventKey.new()
		key.pressed = pressed
		key.keycode = code
		key.physical_keycode = code
		root.push_input(key)


func _click(button: Button) -> void:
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
