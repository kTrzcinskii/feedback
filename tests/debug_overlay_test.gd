## The telemetry overlay is hidden until F3, toggles and updates while paused, and can be opted out of.
## Run: godot --headless --path . -s res://tests/debug_overlay_test.gd
extends SceneTree

const ROOM := preload("res://scenes/levels/progression_room_01.tscn")

var failures: int = 0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var room := ROOM.instantiate() as TestLevel
	root.add_child(room)
	await _frames(2)
	var overlay := room.hud.get_node_or_null("DebugOverlay")
	_check(OS.is_debug_build() and overlay != null, "debug: a debug build loads the overlay")
	if overlay == null:
		_finish()
		return
	var health := overlay.get_node("%Health") as Label
	_check(not overlay.visible, "debug: hidden at the start")

	_press(KEY_F3)
	await _frames(2)
	_check(overlay.visible, "debug: F3 shows it")
	_check(health.text.contains("%d / %d" % [room.player.hp, room.player.max_hp]), "debug: reports HP")
	_check((overlay.get_node("%Room") as Label).text.contains(room.room_subtitle), "debug: names the room")

	_press(KEY_F3)
	await _frames(2)
	_check(not overlay.visible, "debug: F3 hides it again")

	_press(KEY_F3)
	await _frames(2)
	paused = true
	room.player.hp = 1
	await _frames(2)
	_check(overlay.visible and health.text.contains("1 / %d" % room.player.max_hp),
			"debug: keeps updating while the tree is paused")
	_press(KEY_F3)
	await _frames(2)
	_check(not overlay.visible, "debug: F3 works while the tree is paused")
	paused = false
	room.free()
	await _frames(1)

	var opted_out := (load("res://scenes/ui/hud.tscn") as PackedScene).instantiate() as GameHUD
	opted_out.debug_overlay = false
	root.add_child(opted_out)
	await _frames(1)
	_check(opted_out.get_node_or_null("DebugOverlay") == null, "debug: a HUD can opt out of the overlay")
	opted_out.free()
	_finish()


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


func _finish() -> void:
	print("debug_overlay_test: %s (%d failure(s))" % ["FAIL" if failures else "OK", failures])
	quit(1 if failures else 0)


func _check(ok: bool, description: String) -> void:
	if not ok:
		failures += 1
	print(("  ok   " if ok else "  FAIL ") + description)
