## Bug #77: Parry held through a reset needs a fresh press; a tap inside one tick still parries.
## Run: godot --headless --path . -s res://tests/parry_button_input_test.gd
extends SceneTree

const ROOM := preload("res://scenes/levels/collision_test_room.tscn")

var failures: int = 0
var room: TestLevel
var player: PlayerCharacter
var parries: Array = []
var damage: Array = []


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	await _case_77()
	print("parry_button_input_test: %s (%d failure(s))" % ["FAIL" if failures else "OK", failures])
	quit(1 if failures else 0)


## #77: a Parry held through a reset needs a fresh press; a tap inside one tick still parries.
func _case_77() -> void:
	await _room()
	player.use_simulated_input = false
	_parry_event(true)
	await _frames(30)
	player.reset_player_state(Vector2(1000, 0))
	await _frames(5)
	_check(not player.is_parry_active() and not player.is_parry_on_cooldown(),
			"#77 held: Parry held through a reset does not parry on respawn")
	_parry_event(false)
	await _frames(2)
	_parry_event(true)
	await _frames(2)
	_check(player.is_parry_active(), "#77 held: release and press parries again")
	_parry_event(false)
	await _frames(40)

	_parry_event(true)
	_parry_event(false)
	await _frames(2)
	_check(player.is_parry_active(), "#77 tap: a press and release within one tick still starts a parry")
	player.use_simulated_input = true
	await _end()


func _parry_event(pressed: bool) -> void:
	var ev := InputEventAction.new()
	ev.action = &"Parry"
	ev.pressed = pressed
	Input.parse_input_event(ev)


func _frames(count: int) -> void:
	for i in count:
		await process_frame
		await physics_frame


func _hold(dir: Vector2, ticks: int) -> void:
	player.sim_move_dir = dir
	for i in ticks:
		await physics_frame


func _room() -> void:
	room = ROOM.instantiate() as TestLevel
	root.add_child(room)
	player = room.player
	player.use_simulated_input = true
	parries.clear()
	damage.clear()
	player.parry_succeeded.connect(func(t: Object, category: StringName, _d: Vector2, _v: Vector2) -> void:
		parries.append([t, category]))
	player.player_damaged.connect(func(source: Object, hp: int) -> void: damage.append([source, hp]))
	await _hold(Vector2.ZERO, 20)


func _end() -> void:
	room.queue_free()
	await process_frame


func _check(ok: bool, what: String) -> void:
	if not ok:
		failures += 1
	print(("  ok    " if ok else "  FAIL  ") + what)
