## Bug #67: parrying during HURT doesn't leave the fallback sprite looping HURT.
## Run: godot --headless --path . -s res://tests/hurt_animation_loop_test.gd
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
	await _case_67()
	print("hurt_animation_loop_test: %s (%d failure(s))" % ["FAIL" if failures else "OK", failures])
	quit(1 if failures else 0)


## #67: parrying during HURT must not leave the fallback sprite looping HURT.
func _case_67() -> void:
	await _room()
	player.take_damage(1)
	await _parry(Vector2.RIGHT)
	_check(player._prev_animation != PlayerAnimatedSprite.HURT and player._prev_animation != PlayerAnimatedSprite.PARRY,
			"#67 sprite: parrying during HURT remembers %s, not HURT/PARRY" % player._prev_animation)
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
