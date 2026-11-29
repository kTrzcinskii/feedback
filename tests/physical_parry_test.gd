## Headless check of the physical parry gym (FB209, ruleset §2.5.B): the pit is wider than a
## normal jump, an un-parried lunge deals damage without killing, and parrying the lunge and
## jumping carries the player across. The impulse is horizontal only, so the jump is required.
## Run: godot --headless --path . --import && godot --headless --path . -s res://tests/physical_parry_test.gd
extends SceneTree

const GYM := preload("res://scenes/levels/physical_parry_gym.tscn")

var level: TestLevel
var player: PlayerCharacter
var dummy: StrikeDummy
var failures: int = 0
var parries: Array = []
var deaths: int = 0
var dummy_home: Vector2 = Vector2.ZERO


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	level = GYM.instantiate() as TestLevel
	root.add_child(level)
	player = level.get_node("CharacterBody2D") as PlayerCharacter
	player.use_simulated_input = true
	dummy = level.get_node("StrikeDummy") as StrikeDummy
	dummy_home = dummy.global_position
	player.parry_succeeded.connect(_on_parry_succeeded)
	player.player_died.connect(_on_player_died)
	await _reset()

	var ch: float = player.character_height
	var left: Node2D = level.get_node("Floors/GroundLeft")
	var right: Node2D = level.get_node("Floors/GroundRight")
	var left_edge: float = left.global_position.x + (left.get("size") as Vector2).x
	var right_edge: float = right.global_position.x
	var gap: float = right_edge - left_edge
	_check(dummy.is_in_group("parryable_attacks") and dummy.is_in_group("resettable"),
			"gym: the strike dummy is a parryable attack that resets with the room")
	_check(dummy.get_attack_category() == &"physical", "gym: the lunge is a physical attack")
	_check(gap > 0.0, "gym: a pit of %.0f px (%.1f CH) separates the floors" % [gap, gap / ch])

	# §3.2: the ordinary jump range derived from the tunables must stay below the pit width
	var jump_range: float = 2.0 * player.jump_velocity_ch / player.gravity_ch * player.ground_movement_speed_ch * ch
	_check(jump_range < gap, "design: normal jump range %.0f px (%.1f CH) < pit %.0f px (%.1f CH)"
			% [jump_range, jump_range / ch, gap, gap / ch])

	await _check_normal_jump_fails(left_edge, right_edge)
	await _check_unparried_lunge()
	await _check_parry_crosses(0, "parry and jump together", right_edge)
	await _check_parry_crosses(5, "parry, jump 5 ticks later", right_edge)
	await _check_parry_needs_jump(right_edge)
	await _check_reset()

	print("physical_parry_test: %s (%d failure(s))" % ["FAIL" if failures else "OK", failures])
	quit(1 if failures else 0)


## Best-case ordinary running jumps from the lip of the pit must not reach the far ledge:
## one from a step before the edge and one from the last tick the player is still grounded.
func _check_normal_jump_fails(left_edge: float, right_edge: float) -> void:
	# Count the running ticks the player stays grounded (the settle after a reset drifts by
	# ~1e-5 px, so the takeoff is keyed on the tick count rather than a recorded position).
	await _reset()
	var grounded_ticks := 0
	for i in 300:
		await _hold(Vector2.RIGHT, 1)
		if not player.is_on_floor():
			break
		grounded_ticks += 1
	var before_edge: Callable = func(_i: int) -> bool: return player.global_position.x >= left_edge - 6.0
	var last_grounded: Callable = func(i: int) -> bool: return i >= grounded_ticks
	await _attempt_running_jump(before_edge, "a step before the edge", right_edge)
	await _attempt_running_jump(last_grounded, "the last grounded tick (%d)" % grounded_ticks, right_edge)


func _attempt_running_jump(should_jump: Callable, takeoff: String, right_edge: float) -> void:
	await _reset()
	var jumped := false
	var reached_far := false
	var takeoff_x := INF
	var max_x := -INF
	var deaths_before: int = deaths
	for i in 300:
		if not jumped and player.is_on_floor() and should_jump.call(i):
			takeoff_x = player.global_position.x
			player.sim_jump_just_pressed = true
			await _hold(Vector2.RIGHT, 1)
			player.sim_jump_just_pressed = false
			jumped = true
		else:
			await _hold(Vector2.RIGHT, 1)
		max_x = maxf(max_x, player.global_position.x)
		if player.is_on_floor() and player.global_position.x >= right_edge:
			reached_far = true
			break
		if deaths > deaths_before or (jumped and i > 5 and player.is_on_floor()):
			break
	_check(jumped and not reached_far, "normal jump: takeoff from %s (x=%.1f) cannot cross (reached x=%.1f, far ledge at %.0f, fell=%s)"
			% [takeoff, takeoff_x, max_x, right_edge, deaths > deaths_before])


## Contact with the un-parried lunge costs 1 HP and grants invulnerability (§3.6).
func _check_unparried_lunge() -> void:
	await _reset()
	var phases: Array = [_phase_name()]
	for i in 400:
		await _hold(Vector2.ZERO, 1)
		if phases[phases.size() - 1] != _phase_name():
			phases.append(_phase_name())
		if player.hp < player.max_hp:
			break
	_check(phases.size() >= 3 and phases[0] == "REST" and phases[1] == "TELEGRAPH" and phases[2] == "STRIKE",
			"dummy: rests, telegraphs, then strikes (%s)" % [" -> ".join(PackedStringArray(phases))])
	_check(player.hp == player.max_hp - 1 and not player.is_dead,
			"hit: an un-parried lunge deals 1 damage (HP %d/%d), not death" % [player.hp, player.max_hp])
	_check(player.is_invulnerable(), "hit: grants temporary invulnerability")


## Parry the lunge, then jump: the impulse carries the player over the pit.
func _check_parry_crosses(jump_delay: int, label: String, right_edge: float) -> void:
	await _reset()
	var ch: float = player.character_height
	var parries_before: int = parries.size()
	var deaths_before: int = deaths
	await _parry_when_lunging(jump_delay)
	await _hold(Vector2.ZERO, 2)
	_check(parries.size() == parries_before + 1, "%s: the lunge is parried exactly once" % label)
	if parries.size() != parries_before + 1:
		return
	var outcome: Array = parries[parries.size() - 1]
	_check(outcome[0] == &"physical", "%s: parry category is 'physical'" % label)
	var impulse_vx: float = (outcome[1] as Vector2).x
	_check(impulse_vx > 0.0, "%s: impulse carries the player right, away from the dummy (%.0f px/s = %.1f CH/s)"
			% [label, impulse_vx, impulse_vx / ch])
	_check(player.hp == player.max_hp and not player.is_dead, "%s: a parried lunge deals no damage" % label)
	_check(dummy.phase == StrikeDummy.Phase.RECOVER, "%s: the dummy recoils" % label)
	var landed := false
	for i in 240:
		await _hold(Vector2.ZERO, 1)
		if player.is_on_floor() and player.global_position.x >= right_edge:
			landed = true
			break
		if deaths > deaths_before:
			break
	_check(landed, "%s: lands on the far ledge (x = %.0f, HP %d/%d)" % [label, player.global_position.x, player.hp, player.max_hp])


## The physical impulse is horizontal only: without the jump the player slides into the pit.
## On the ground the slide bleeds off through friction instead of keeping its speed.
func _check_parry_needs_jump(right_edge: float) -> void:
	await _reset()
	var parries_before: int = parries.size()
	var deaths_before: int = deaths
	await _parry_when_lunging(-1)
	var landed := false
	var max_x := -INF
	var grounded_vx: Array[float] = []
	for i in 240:
		await _hold(Vector2.ZERO, 1)
		max_x = maxf(max_x, player.global_position.x)
		if player.is_on_floor():
			grounded_vx.append(player.velocity.x)
		if player.is_on_floor() and player.global_position.x >= right_edge:
			landed = true
			break
		if deaths > deaths_before:
			break
	_check(parries.size() == parries_before + 1 and not landed and deaths > deaths_before,
			"parry only: momentum alone drops into the pit (max x %.0f), so the jump is required" % max_x)
	# Samples before the lunge lands are 0, so compare the peak with the last grounded speed:
	# without friction the slide would still run at its launch speed when it reaches the edge.
	var peak_vx: float = grounded_vx.max() if not grounded_vx.is_empty() else 0.0
	var last_vx: float = grounded_vx[grounded_vx.size() - 1] if not grounded_vx.is_empty() else 0.0
	_check(grounded_vx.size() >= 2 and last_vx < peak_vx, "parry only: the grounded slide decelerates (%.0f -> %.0f px/s over %d grounded ticks)"
			% [peak_vx, last_vx, grounded_vx.size()])
	await _reset()


func _check_reset() -> void:
	await _reset()
	_check(dummy.phase == StrikeDummy.Phase.REST and dummy.global_position.is_equal_approx(dummy_home),
			"reset: dummy back at %s at rest" % dummy_home)
	_check(player.hp == player.max_hp and not player.is_dead and player.velocity == Vector2.ZERO
			and player.global_position.distance_to(level._initial_spawn_pos) < 10.0,
			"reset: player restored at %s with full HP" % player.global_position)


## Waits for the lunge to approach, then parries towards the dummy (left) for a single tick.
## jump_delay >= 0 presses jump that many ticks after the parry tick (0 = same tick); -1 never jumps.
func _parry_when_lunging(jump_delay: int) -> void:
	for i in 600:
		if dummy.phase == StrikeDummy.Phase.STRIKE and player.global_position.x - dummy.global_position.x <= 150.0:
			player.sim_parry_dir = Vector2.LEFT
			player.sim_parry_pressed = true
			if jump_delay == 0:
				player.sim_jump_just_pressed = true
			await _hold(Vector2.ZERO, 1)
			player.sim_parry_pressed = false
			player.sim_parry_dir = Vector2.INF
			player.sim_jump_just_pressed = false
			for j in range(1, jump_delay + 1):
				if j == jump_delay:
					player.sim_jump_just_pressed = true
				await _hold(Vector2.ZERO, 1)
			player.sim_jump_just_pressed = false
			return
		await _hold(Vector2.ZERO, 1)


func _phase_name() -> String:
	return StrikeDummy.Phase.keys()[dummy.phase]


func _on_parry_succeeded(_target: Object, category: StringName, _direction: Vector2, resulting_velocity: Vector2) -> void:
	parries.append([category, resulting_velocity])


func _on_player_died(_source: Object) -> void:
	deaths += 1


func _reset() -> void:
	level.reset_room()
	await _hold(Vector2.ZERO, 30)


func _hold(dir: Vector2, ticks: int) -> void:
	player.sim_move_dir = dir
	for i in ticks:
		await physics_frame


func _check(ok: bool, what: String) -> void:
	if not ok:
		failures += 1
	print(("  ok    " if ok else "  FAIL  ") + what)
