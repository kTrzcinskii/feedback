## Bug #73: a parry restarts the projectile's lifetime.
## Run: godot --headless --path . -s res://tests/parried_projectile_lifetime_test.gd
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
	await _case_73()
	print("parried_projectile_lifetime_test: %s (%d failure(s))" % ["FAIL" if failures else "OK", failures])
	quit(1 if failures else 0)


## #73: a parry restarts the projectile's lifetime.
func _case_73() -> void:
	await _room()
	var shot := ParryableProjectile.new()
	room.add_child(shot)
	shot.configure(Vector2(1000, -300), Vector2.LEFT, 10.0)
	await physics_frame
	shot._lifetime = shot.max_lifetime - 0.05
	shot.on_parried(null, Vector2.RIGHT)
	await _hold(Vector2.ZERO, 10)
	_check(is_instance_valid(shot), "#73 lifetime: a shot parried near the end of its lifetime keeps flying")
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
