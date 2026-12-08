## Bug #62: holding the slide direction doesn't brake parry momentum harder than releasing.
## Run: godot --headless --path . -s res://tests/slide_hold_forward_test.gd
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
	await _case_62()
	print("slide_hold_forward_test: %s (%d failure(s))" % ["FAIL" if failures else "OK", failures])
	quit(1 if failures else 0)


## #62: holding the slide direction keeps parry momentum at least as long as releasing.
func _case_62() -> void:
	await _room()
	var run_speed: float = player.ground_movement_speed_ch * player.character_height
	var released := await _slide_ticks_above(run_speed, Vector2.ZERO)
	var held := await _slide_ticks_above(run_speed, Vector2.RIGHT)
	_check(held >= released, "#62 slide: holding forward stays above run speed %d ticks vs %d released"
			% [held, released])
	await _end()


func _slide_ticks_above(run_speed: float, dir: Vector2) -> int:
	player.reset_player_state(Vector2(24, 0))
	await _hold(Vector2.ZERO, 30)
	await _parry(Vector2.LEFT)
	var ticks := 0
	for i in 90:
		await _hold(dir, 1)
		if absf(player.velocity.x) <= run_speed + 1e-3:
			break
		ticks += 1
	await _hold(dir, 30)
	return ticks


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
