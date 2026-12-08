## Bug #58/#60: enemies have their own physics layer: contact damage works, they aren't terrain.
## Run: godot --headless --path . -s res://tests/enemy_body_layers_test.gd
extends SceneTree

const ROOM := preload("res://scenes/levels/collision_test_room.tscn")
const ENEMY := preload("res://scenes/enemies/ranged_enemy.tscn")

var failures: int = 0
var room: TestLevel
var player: PlayerCharacter
var parries: Array = []
var damage: Array = []


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	await _case_58()
	await _case_60()
	print("enemy_body_layers_test: %s (%d failure(s))" % ["FAIL" if failures else "OK", failures])
	quit(1 if failures else 0)


## #58: walking into an enemy body deals contact damage.
func _case_58() -> void:
	await _room()
	var enemy := _enemy(Vector2(420, 0))
	await _hold(Vector2.RIGHT, 60)
	_check(damage.any(func(d: Array) -> bool: return d[0] == enemy),
			"#58 contact: walking into a stationary Sentinel damages the player (HP %d)" % player.hp)
	await _end()


## #60: enemies are not terrain: no wall parry off them, no standing on them, no projectile tunnelling.
func _case_60() -> void:
	await _room()
	_enemy(Vector2(420, 0))
	player.reset_player_state(Vector2(350, 0))
	await _hold(Vector2.ZERO, 20)
	await _parry(Vector2.RIGHT)
	await _hold(Vector2.ZERO, 20)
	_check(not parries.any(func(p: Array) -> bool: return p[1] == &"surface"),
			"#60 parry: parrying toward a Sentinel body is not a surface parry")

	_enemy(Vector2(1000, 0))
	player.reset_player_state(Vector2(1000, -200))
	await _hold(Vector2.ZERO, 50)
	_check(player.is_on_floor() and player.global_position.y > -1.0,
			"#60 stand: the player falls through the Sentinel to the floor (y %.1f)" % player.global_position.y)

	_enemy(Vector2(1880, 0))
	var shot := ParryableProjectile.new()
	room.add_child(shot)
	shot.configure(Vector2(1840, -32), Vector2.RIGHT, 6000.0)
	await _hold(Vector2.ZERO, 2)
	_check(not is_instance_valid(shot), "#60 tunnel: a fast shot through a Sentinel still stops at the wall behind it")
	await _end()


func _enemy(pos: Vector2) -> RangedEnemy:
	var enemy := ENEMY.instantiate() as RangedEnemy
	enemy.movement_type = RangedEnemy.MovementType.STATIONARY
	enemy.attack_range = 0.0
	enemy.position = pos
	enemy.name = "Sentinel"
	room.add_child(enemy)
	return enemy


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
