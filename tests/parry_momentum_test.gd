extends SceneTree

const ROOM := preload("res://scenes/levels/collision_test_room.tscn")
const EXPECTED_SURFACE_PARRY_IMPULSE_MULTIPLIER := 0.75

var player: PlayerCharacter
var failures: int = 0
var outcomes: Array = []


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var room := ROOM.instantiate()
	root.add_child(room)
	player = room.get_node("CharacterBody2D") as PlayerCharacter
	player.use_simulated_input = true
	player.parry_succeeded.connect(func(_t: Object, category: StringName, _d: Vector2, v: Vector2) -> void:
		outcomes.append([category, v]))
	var ch := player.character_height
	var run_speed: float = player.ground_movement_speed_ch * ch

	_check(is_equal_approx(player.surface_parry_impulse_multiplier, EXPECTED_SURFACE_PARRY_IMPULSE_MULTIPLIER),
			"surface: impulse multiplier is 0.75")
	await _settle(Vector2(120.0, 8.0))
	player.parry_direction = Vector2.LEFT
	player.apply_surface_parry_bounce(Vector2.RIGHT, 0.0)
	var expected_default_impulse: float = player.surface_parry_impulse_ch \
			* EXPECTED_SURFACE_PARRY_IMPULSE_MULTIPLIER * ch
	_check(is_equal_approx(player.velocity.length(), expected_default_impulse),
			"surface: default impulse is reduced by the configured multiplier")

	player.velocity = Vector2.ZERO
	player.apply_surface_parry_bounce(Vector2.RIGHT, 0.0, 1.0, 12.0)
	_check(is_equal_approx(player.velocity.length(), 12.0 * EXPECTED_SURFACE_PARRY_IMPULSE_MULTIPLIER * ch),
			"surface: custom impulses receive the same reduction")

	player.velocity = Vector2(0.0, 1000.0)
	player.parry_direction = Vector2.DOWN
	player.apply_surface_parry_bounce(Vector2.UP, 1.0)
	var max_surface_parry_speed: float = 2.0 * run_speed
	_check(is_equal_approx(player.velocity.length(), max_surface_parry_speed),
			"surface: bounce speed is capped at twice ordinary ground speed")

	player.velocity = Vector2.ZERO
	player.apply_parry_impulse(Vector2(3.0 * run_speed, 0.0))
	_check(is_equal_approx(player.velocity.length(), 3.0 * run_speed),
			"physical: non-surface impulses are not subject to the surface speed cap")

	for vy: float in [-500.0, 0.0, 900.0]:
		player.velocity = Vector2(200.0, vy)
		player.apply_parry_impulse(Vector2(0.0, -800.0))
		_check(player.velocity.is_equal_approx(Vector2(200.0, -800.0)),
				"physical: an upward launch is the same from vy=%.0f and keeps sideways speed (%s)" % [vy, player.velocity])
	player.velocity = Vector2(0.0, -1000.0)
	player.apply_parry_impulse(Vector2(0.0, -800.0))
	_check(player.velocity.is_equal_approx(Vector2(0.0, -1000.0)), "physical: a parry never slows a faster player down")

	await _settle(Vector2(24.0, 8.0))
	await _parry(Vector2.LEFT)
	_check(_last_category() == &"surface", "wall parry: succeeds against the wall (%s)" % [_last_category()])
	var launch_vx := player.velocity.x
	var slide := await _measure_slide(Vector2.ZERO)
	_check(launch_vx > 0.0 and slide["stopped"], "slide: a grounded wall parry slides and stops (%.0f px/s -> 0 in %d ticks, %.0f px = %.1f CH)"
			% [launch_vx, slide["ticks"], slide["distance"], slide["distance"] / ch])
	_check(slide["ticks"] <= 60, "slide: stops within a second (%d ticks)" % slide["ticks"])
	_check(slide["distance"] < 4.0 * ch, "slide: travels less than 4 CH (%.1f CH)" % (slide["distance"] / ch))
	_check(slide["monotonic"], "slide: decelerates steadily instead of keeping its speed")
	_check(not player.has_parry_momentum and player.velocity.x == 0.0 and player.is_on_floor(),
			"slide: momentum is cleared once the slide ends")

	await _settle(Vector2(24.0, 8.0))
	await _parry(Vector2.LEFT)
	var run := await _measure_slide(Vector2.RIGHT)
	_check(run["stopped"] and is_equal_approx(player.velocity.x, run_speed) and run["distance"] < 4.0 * ch,
			"slide: holding the same direction settles into an ordinary run (%.0f px/s after %d ticks, %.1f CH)"
			% [player.velocity.x, run["ticks"], run["distance"] / ch])

	await _settle(Vector2(24.0, 8.0))
	await _parry(Vector2.LEFT)
	var brake := await _measure_slide(Vector2.LEFT)
	_check(brake["stopped"] and brake["zero_ticks"] < slide["zero_ticks"],
			"slide: pushing against the momentum stops it sooner (zero after %d ticks vs %d with no input)"
			% [brake["zero_ticks"], slide["zero_ticks"]])

	await _settle(Vector2(1918.0, 8.0))
	await _parry(Vector2.RIGHT)
	_check(_last_category() == &"surface" and player.velocity.x < 0.0, "wall parry: the right wall launches the player left")
	await _hold(Vector2.ZERO, 3)
	await _jump()
	var air_vx: Array[float] = []
	var landed := false
	for i in 240:
		await _hold(Vector2.ZERO, 1)
		if player.is_on_floor():
			landed = true
			break
		air_vx.append(absf(player.velocity.x))
	var kept: bool = not air_vx.is_empty() and air_vx[0] > 0.0
	for i in range(1, air_vx.size()):
		if absf(air_vx[i] - air_vx[0]) > 1e-3:
			kept = false
	var air_min: float = air_vx.min() if not air_vx.is_empty() else 0.0
	var air_max: float = air_vx.max() if not air_vx.is_empty() else 0.0
	_check(landed and kept, "jump: momentum is kept constant through the air (%.0f px/s for %d ticks, min %.0f max %.0f)"
			% [air_vx[0] if not air_vx.is_empty() else 0.0, air_vx.size(), air_min, air_max])
	await _hold(Vector2.ZERO, 2)
	_check(not player.has_parry_momentum and player.velocity.x == 0.0, "jump: landing clears the momentum")

	await _settle(Vector2(120.0, 8.0))
	player.apply_parry_impulse(Vector2(12.0 * ch, 0.0))
	var lunge := await _measure_slide(Vector2.ZERO)
	_check(lunge["stopped"] and lunge["ticks"] <= 60 and lunge["distance"] < 4.0 * ch,
			"physical: a grounded 12 CH/s impulse slides to a stop (%d ticks, %.1f CH)" % [lunge["ticks"], lunge["distance"] / ch])

	var up_right := Vector2(1.0, -1.0).normalized()
	var before: int = outcomes.size()
	await _settle(Vector2(120.0, 8.0))
	await _parry(Vector2(-1.0, 1.0).normalized())
	_check(outcomes.size() == before + 1 and _last_category() == &"surface",
			"diagonal: a down-left parry hits the floor (%s)" % [_last_category()])
	_check(_last_velocity().normalized().dot(up_right) > 0.999, "diagonal: a down-left parry on the floor launches up-right (%s)"
			% [_last_velocity()])
	await _hold(Vector2.ZERO, 2)
	_check(not player.is_on_floor(), "diagonal: the launch lifts the player off the floor")
	await _until_grounded()

	before = outcomes.size()
	await _settle(Vector2(24.0, 8.0))
	await _parry(Vector2(-1.0, 1.0).normalized())
	_check(outcomes.size() == before + 1 and _last_velocity().normalized().dot(up_right) > 0.999,
			"diagonal: a down-left parry next to a wall launches up-right too (%s)" % [_last_velocity()])
	await _until_grounded()

	before = outcomes.size()
	await _settle(Vector2(24.0, 8.0))
	await _parry(Vector2.LEFT)
	_check(outcomes.size() == before + 1 and _last_velocity().normalized().dot(Vector2.RIGHT) > 0.99,
			"axis: a left parry against the wall launches straight right (%s)" % [_last_velocity()])
	await _settle(Vector2(120.0, 8.0))
	before = outcomes.size()
	await _parry(Vector2.DOWN)
	_check(outcomes.size() == before + 1 and _last_velocity().normalized().dot(Vector2.UP) > 0.999,
			"axis: a down parry on the floor launches straight up (%s)" % [_last_velocity()])
	await _until_grounded()

	print("parry_momentum_test: %s (%d failure(s))" % ["FAIL" if failures else "OK", failures])
	quit(1 if failures else 0)


func _last_category() -> StringName:
	return outcomes[outcomes.size() - 1][0] if not outcomes.is_empty() else &""


func _last_velocity() -> Vector2:
	return outcomes[outcomes.size() - 1][1] if not outcomes.is_empty() else Vector2.ZERO


func _measure_slide(move_dir: Vector2) -> Dictionary:
	var start_x := player.global_position.x
	var start_sign: float = signf(player.velocity.x)
	var ticks := 0
	var zero_ticks := 0
	var last_vx: float = absf(player.velocity.x)
	var monotonic := true
	for i in 90:
		await _hold(move_dir, 1)
		ticks += 1
		if absf(player.velocity.x) > last_vx + 1e-6:
			monotonic = false
		last_vx = absf(player.velocity.x)
		if zero_ticks == 0 and (last_vx <= 1e-6 or signf(player.velocity.x) != start_sign):
			zero_ticks = ticks
		if not player.has_parry_momentum:
			break
	return {"stopped": not player.has_parry_momentum, "ticks": ticks, "zero_ticks": zero_ticks,
			"distance": absf(player.global_position.x - start_x), "monotonic": monotonic}


func _parry(p_dir: Vector2) -> void:
	player.sim_parry_dir = p_dir
	player.sim_parry_pressed = true
	await physics_frame
	await physics_frame
	player.sim_parry_pressed = false
	player.sim_parry_dir = Vector2.INF


func _jump() -> void:
	player.sim_jump_just_pressed = true
	await _hold(Vector2.ZERO, 1)
	player.sim_jump_just_pressed = false


func _settle(pos: Vector2) -> void:
	player.reset_player_state(pos)
	player.sim_jump_just_pressed = false
	player.sim_parry_pressed = false
	await _hold(Vector2.ZERO, 30)


func _hold(dir: Vector2, ticks: int) -> void:
	player.sim_move_dir = dir
	for i in ticks:
		await physics_frame


func _until_grounded() -> void:
	for i in 240:
		await _hold(Vector2.ZERO, 1)
		if player.is_on_floor():
			return


func _check(ok: bool, what: String) -> void:
	if not ok:
		failures += 1
	print(("  ok    " if ok else "  FAIL  ") + what)
