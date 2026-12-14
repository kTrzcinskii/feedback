## Bug #76: death tint fits the reset delay; dying in the exit tick restarts the room.
## Run: godot --headless --path . -s res://tests/death_reset_flow_test.gd
extends SceneTree

const ROOM := preload("res://scenes/levels/collision_test_room.tscn")
const ROOM_02 := preload("res://scenes/levels/progression_room_02.tscn")

var failures: int = 0
var room: TestLevel
var player: PlayerCharacter
var parries: Array = []
var damage: Array = []


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	await _case_76()
	print("death_reset_flow_test: %s (%d failure(s))" % ["FAIL" if failures else "OK", failures])
	quit(1 if failures else 0)


## #76: death tint fits the reset delay; dying in the exit tick restarts instead of changing room.
func _case_76() -> void:
	await _room()
	var feel := root.get_node("/root/GameFeel")
	_check(feel.death_duration <= room.death_reset_delay + 1e-6,
			"#76 tint: death tint (%.2fs) is not cut short by the room reset (%.2fs)" % [feel.death_duration, room.death_reset_delay])
	var scene_before := current_scene
	var service := root.get_node("/root/LevelTransition") as LevelTransitionService
	service.transition_to(ROOM_02, &"entry", player)
	player.instant_kill()
	await _frames(4)
	_check(current_scene == scene_before and not service._transition_pending,
			"#76 exit: dying in the same tick as touching the exit cancels the room change")
	await _end()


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
