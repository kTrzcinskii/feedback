## Bug #63: parrying a shot that is flying away doesn't send it back into the player.
## Run: godot --headless --path . -s res://tests/receding_projectile_parry_test.gd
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
	await _case_63()
	print("receding_projectile_parry_test: %s (%d failure(s))" % ["FAIL" if failures else "OK", failures])
	quit(1 if failures else 0)


## #63: parrying a shot that is already flying away doesn't send it back into the player.
func _case_63() -> void:
	await _room()
	var shot := ParryableProjectile.new()
	room.add_child(shot)
	var origin := player.get_parry_origin_global()
	shot.configure(origin + Vector2(140, 0), Vector2.LEFT, 100.0)
	for i in 120:
		await _hold(Vector2.ZERO, 1)
		if is_instance_valid(shot) and shot.global_position.x - origin.x <= 40.0:
			break
	await _parry(Vector2.RIGHT)
	await _hold(Vector2.ZERO, 16)
	await _parry(Vector2.RIGHT)
	await _hold(Vector2.ZERO, 90)
	_check(parries.size() == 1 and damage.is_empty() and player.hp == player.max_hp,
			"#63 receding: one parry, no damage (parries %d, HP %d)" % [parries.size(), player.hp])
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
