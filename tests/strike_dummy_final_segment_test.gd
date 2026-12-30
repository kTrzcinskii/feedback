## Bug #66: the last tick of the strike dummy's lunge can still hit or be parried.
## Run: godot --headless --path . -s res://tests/strike_dummy_final_segment_test.gd
extends SceneTree

const ROOM := preload("res://scenes/levels/collision_test_room.tscn")
const STRIKE_DUMMY := preload("res://scenes/enemies/strike_dummy.tscn")

var failures: int = 0
var room: TestLevel
var player: PlayerCharacter
var parries: Array = []
var damage: Array = []


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	await _case_66()
	print("strike_dummy_final_segment_test: %s (%d failure(s))" % ["FAIL" if failures else "OK", failures])
	quit(1 if failures else 0)


## #66: the last tick of the dummy's lunge can still hit or be parried.
func _case_66() -> void:
	await _room()
	var dummy := STRIKE_DUMMY.instantiate() as StrikeDummy
	dummy.rest_duration = 0.1
	dummy.telegraph_duration = 0.1
	dummy.position = Vector2(1000, -200)
	room.add_child(dummy)
	await physics_frame
	var end_pos: Vector2 = dummy.global_position + Vector2.RIGHT * dummy.strike_distance
	var seen_active_at_end := false
	for i in 120:
		await physics_frame
		if dummy.is_attack_active() and dummy.global_position.is_equal_approx(end_pos):
			seen_active_at_end = true
	_check(seen_active_at_end, "#66 lunge: the player's tick still sees the strike active at the lunge end point")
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
