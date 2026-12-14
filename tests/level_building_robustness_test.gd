## Bug #75: chunked terrain bounds, offset spline spawn, mis-configured room transitions.
## Run: godot --headless --path . -s res://tests/level_building_robustness_test.gd
extends SceneTree

const ROOM := preload("res://scenes/levels/collision_test_room.tscn")
const EMITTER := preload("res://scenes/hazards/projectile_emitter.tscn")
const ROOM_02 := preload("res://scenes/levels/progression_room_02.tscn")

var failures: int = 0
var room: TestLevel
var player: PlayerCharacter
var parries: Array = []
var damage: Array = []


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	await _case_75()
	print("level_building_robustness_test: %s (%d failure(s))" % ["FAIL" if failures else "OK", failures])
	quit(1 if failures else 0)


## #75: level-building robustness (chunked terrain bounds, offset spline spawn).
func _case_75() -> void:
	await _room()
	var chunk := Node2D.new()
	var body := StaticBody2D.new()
	var shape := CollisionShape2D.new()
	shape.shape = RectangleShape2D.new()
	(shape.shape as RectangleShape2D).size = Vector2(100, 100)
	body.position = Vector2(5000, 0)
	chunk.add_child(body)
	body.add_child(shape)
	body.owner = chunk
	shape.owner = chunk
	var packed := PackedScene.new()
	packed.pack(chunk)
	chunk.free()
	room.add_child(packed.instantiate())
	room._bounds_ready = false
	_check(room.get_projectile_bounds().has_point(Vector2(5000, 0)),
			"#75 bounds: terrain inside an instanced chunk extends the projectile bounds")

	var path := Path2D.new()
	path.curve = Curve2D.new()
	path.curve.add_point(Vector2.ZERO)
	path.curve.add_point(Vector2(200, 0))
	path.position = Vector2(1200, -300)
	room.add_child(path)
	var emitter := EMITTER.instantiate() as ProjectileEmitter
	emitter.auto_start = false
	emitter.position = Vector2(900, -300)
	room.add_child(emitter)
	emitter.path_node = emitter.get_path_to(path)
	emitter.path_mode = ProjectileEmitter.PathMode.SPLINE
	var shots: Array = []
	emitter.projectile_launched.connect(func(p: ParryableProjectile) -> void: shots.append(p))
	emitter.fire_once()
	_check(shots.size() == 1 and (shots[0] as Node2D).global_position.distance_to(path.global_position) < 0.5,
			"#75 spline: a shot on an external path spawns at the path start, not the emitter")
	await _end()

	var service := root.get_node("/root/LevelTransition") as LevelTransitionService
	room = ROOM.instantiate() as TestLevel
	root.add_child(room)
	await physics_frame
	room.player.hp = 2
	var plain := PackedScene.new()
	var plain_root := Node2D.new()
	plain.pack(plain_root)
	plain_root.free()
	_check(service.transition_to(plain, &"entry", room.player) == OK, "#75 transition: starts toward a non-TestLevel room")
	await _frames(4)
	_check(service._pending.is_empty(), "#75 transition: pending state clears without a TestLevel to consume it")
	room.queue_free()

	room = ROOM.instantiate() as TestLevel
	root.add_child(room)
	await physics_frame
	room.player.hp = 2
	room.player.credits = 1
	room.player.consumable_slots[1] = PlayerCharacter.Item.SHIELD
	service.transition_to(ROOM_02, &"no_such_start", room.player)
	await _frames(4)
	var dest := current_scene as TestLevel
	_check(dest != null and dest.player.hp == 2, "#75 transition: HP carries over even with a mistyped start_id")
	_check(dest != null and dest.player.credits == 1 and dest.player.consumable_slots[1] == PlayerCharacter.Item.SHIELD,
			"#75 transition: credits and consumables carry over even with a mistyped start_id")
	room.queue_free()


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
