## Bug #59: a projectile that hurt the player can't also be parried in the same tick.
## Run: godot --headless --path . -s res://tests/same_tick_damage_parry_test.gd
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
	await _case_59()
	print("same_tick_damage_parry_test: %s (%d failure(s))" % ["FAIL" if failures else "OK", failures])
	quit(1 if failures else 0)


## #59: a projectile that hurt the player can't also be parried in the same tick.
func _case_59() -> void:
	await _room()
	player.reset_player_state(Vector2(1000, -300))
	await _hold(Vector2.ZERO, 20)
	player.sim_parry_dir = Vector2.RIGHT
	player.sim_parry_pressed = true
	await physics_frame
	player.velocity = Vector2(0, -1500)
	var shot := ParryableProjectile.new()
	room.add_child(shot)
	shot.configure(player.get_parry_origin_global() + Vector2.from_angle(deg_to_rad(-60)) * 33.0, Vector2.LEFT, 0.0)
	await _hold(Vector2.ZERO, 1)
	await _hold(Vector2.ZERO, 3)
	_check(damage.size() == 1 and parries.is_empty(),
			"#59 same tick: damaged once and not parried (damage %d, parries %d)" % [damage.size(), parries.size()])
	await _end()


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
