## Bug #61: the underside of a one-way platform is not a parry surface; the top still is.
## Run: godot --headless --path . -s res://tests/one_way_platform_parry_test.gd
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
	await _case_61()
	print("one_way_platform_parry_test: %s (%d failure(s))" % ["FAIL" if failures else "OK", failures])
	quit(1 if failures else 0)


## #61: the underside of a one-way platform is not a parry surface; the top still is.
func _case_61() -> void:
	await _room()
	player.reset_player_state(Vector2(1100, 0))
	await _hold(Vector2.ZERO, 20)
	await _parry(Vector2.UP)
	await _hold(Vector2.ZERO, 30)
	_check(parries.is_empty(), "#61 underside: an up parry under PlatformLow does not succeed")

	parries.clear()
	player.reset_player_state(Vector2(1100, -94))
	await _hold(Vector2.ZERO, 20)
	await _parry(Vector2.DOWN)
	await _hold(Vector2.ZERO, 50)
	_check(parries.size() == 1 and parries[0][1] == &"surface",
			"#61 top: a down parry on top of PlatformLow still launches the player")
	await _end()


func _parry(dir: Vector2) -> void:
	player.sim_parry_dir = dir
	player.sim_parry_pressed = true
	await physics_frame
	await physics_frame
	player.sim_parry_pressed = false
	player.sim_parry_dir = Vector2.INF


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
