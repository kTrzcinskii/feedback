## Verify the strike dummy intro room is reachable and each of its steps can be cleared.
## Run: godot --headless --path . -s res://tests/strike_dummy_intro_test.gd
extends SceneTree

const ROOM := preload("res://scenes/levels/strike_dummy_intro.tscn")
const PREVIOUS_ROOM := preload("res://scenes/levels/progression_room_02.tscn")

var level: TestLevel
var player: PlayerCharacter
var failures: int = 0
var parries: int = 0
var deaths: int = 0
var hits: int = 0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var previous := PREVIOUS_ROOM.instantiate()
	var exit := previous.get_node_or_null("ExitToStrikeDummyIntro") as LevelExit
	_check(exit != null and exit.destination_level == ROOM and exit.destination_start_id == &"entry",
			"room 02 exits into the strike dummy intro at 'entry'")
	previous.free()

	level = ROOM.instantiate() as TestLevel
	root.add_child(level)
	player = level.get_node("CharacterBody2D") as PlayerCharacter
	player.use_simulated_input = true
	player.parry_succeeded.connect(_on_parry_succeeded)
	player.player_died.connect(_on_player_died)
	player.player_damaged.connect(_on_player_damaged)
	var start := level.get_node("SpawnPoint") as LevelStart
	_check(start != null and start.start_id == &"entry", "room has an 'entry' start marker")

	var watch := level.get_node("WatchDummy") as StrikeDummy
	var parry_dummy := level.get_node("ParryDummy") as StrikeDummy
	var launch := level.get_node("LaunchDummy") as StrikeDummy
	var gap := level.get_node("GapDummy") as StrikeDummy
	var path_homes := {}
	for dummy: StrikeDummy in [watch, parry_dummy, launch, gap]:
		path_homes[dummy.name] = (dummy.get_node("TutorialPath") as Node2D).global_position
	var spawn_x: float = start.global_position.x
	# Hits come from the ram's face, so that is where the lunge reaches
	var watch_reach: float = watch.global_position.x + watch.get_hit_offset().x - watch.strike_distance - watch.hit_radius
	_check(watch.get_impulse_direction().x < 0.0 and watch_reach > spawn_x + 32.0,
			"step 1: the first dummy lunges toward the player but cannot reach the spawn")
	for dummy: StrikeDummy in [watch, parry_dummy]:
		_check(dummy.strike_speed < 1440.0 and dummy.telegraph_duration > 0.8,
				"%s: winds up longer and lunges slower than the default dummy" % dummy.name)

	var ch: float = player.character_height
	var near := level.get_node("Floors/GroundNear") as Node2D
	var ditch := level.get_node("Floors/DitchFloor") as Node2D
	var far := level.get_node("Floors/GroundFar") as Node2D
	var near_edge: float = near.global_position.x + (near.get("size") as Vector2).x
	var far_edge: float = far.global_position.x
	var jump_range: float = 2.0 * player.jump_velocity_ch / player.gravity_ch * player.ground_movement_speed_ch * ch
	var jump_height: float = player.jump_velocity_ch * player.jump_velocity_ch / (2.0 * player.gravity_ch) * ch
	_check(far_edge - near_edge > jump_range, "step 4: gap %.0f px is wider than a normal jump (%.0f px)"
			% [far_edge - near_edge, jump_range])
	var gap_lunge_end: float = gap.global_position.x + gap.get_hit_offset().x + gap.strike_distance
	_check(gap.get_impulse_direction().x > 0.0 and gap_lunge_end < near_edge,
			"step 4: the gap dummy lunges toward the gap and stops short of the edge")
	var ditch_top: float = ditch.global_position.y
	var low_top: float = (level.get_node("DitchSteps/LowStep") as Node2D).global_position.y - 14.0
	var high_top: float = (level.get_node("DitchSteps/HighStep") as Node2D).global_position.y - 14.0
	_check(ditch_top > jump_height and ditch_top - low_top < jump_height and low_top - high_top < jump_height
			and high_top < jump_height, "step 4: a miss drops into a %.0f px ditch (not death), escaped only by the left steps (jump %.0f px)"
			% [ditch_top, jump_height])
	_check(ditch_top + 32.0 < level.fall_limit_y, "step 4: the ditch floor sits above the fall-death line")

	await _reset()
	player.global_position = Vector2(parry_dummy.global_position.x - parry_dummy.strike_distance - 200.0, 0.0)
	await _hold(Vector2.ZERO, 2)
	await _walk_and_parry(parry_dummy, Vector2.RIGHT)
	await _hold(Vector2.ZERO, 30)
	_check(parries == 1 and hits == 0, "step 2: walking in and parrying the lunge takes no hit")

	var paths_sit_still := true
	for dummy: StrikeDummy in [watch, parry_dummy, launch, gap]:
		var path := dummy.get_node("TutorialPath") as Node2D
		paths_sit_still = paths_sit_still and path.global_position.is_equal_approx(path_homes[dummy.name])
	_check(paths_sit_still, "tutorial paths sit at the dummies' rest spots while the dummies lunge")

	await _reset()
	var launch_spot: float = launch.global_position.x + launch.strike_distance - 96.0
	player.global_position = Vector2(launch_spot, 0.0)
	await _hold(Vector2.ZERO, 2)
	await _parry_lunge(launch, Vector2.LEFT, false)
	await _hold(Vector2.ZERO, 60)
	var thrown: float = player.global_position.x - launch_spot
	_check(parries == 1 and hits == 0 and thrown > 2.0 * ch,
			"step 3: parry alone shoves the player %.1f CH forward" % (thrown / ch))

	await _reset()
	player.global_position = Vector2(launch_spot, 0.0)
	await _hold(Vector2.ZERO, 2)
	await _parry_lunge(launch, Vector2.LEFT, true)
	for i in 120:
		await _hold(Vector2.ZERO, 1)
		if player.is_on_floor():
			break
	var flown: float = player.global_position.x - launch_spot
	_check(parries == 1 and flown > thrown + 2.0 * ch and player.global_position.x < gap.global_position.x - 64.0,
			"step 3: parry + jump flies %.1f CH and lands safely before the gap dummy" % (flown / ch))

	await _reset()
	player.global_position = Vector2(gap_lunge_end - 96.0, 0.0)
	await _hold(Vector2.ZERO, 2)
	var deaths_before := deaths
	await _parry_lunge(gap, Vector2.LEFT, true)
	var landed := false
	for i in 240:
		await _hold(Vector2.ZERO, 1)
		if player.is_on_floor() and player.global_position.x >= far_edge:
			landed = true
			break
		if deaths > deaths_before:
			break
	_check(landed and hits == 0, "step 4: parry + jump lands on the far ledge (x = %.0f)" % player.global_position.x)

	var up := level.get_node("UpDummy") as StrikeDummy
	var pad := level.get_node("UpSteps/LaunchPad") as Node2D
	var takeoff := pad.global_position + Vector2((pad.get("size") as Vector2).x * 0.5 - 10.0, -14.0)
	var ledge := level.get_node("Floors/HighLedge") as Node2D
	# Fixed press times, as a human will not hit the perfect tick; by 28 ticks the player is already falling.
	# The ram hits with its face, so the jump must happen by the time it turns red (offset 0 at the latest);
	# jumping up to 12 ticks early is fine.
	for offset: int in [-12, -6, 0]:
		for press_delay: int in [12, 18, 28]:
			for parry_dir: Vector2 in [Vector2.DOWN, Vector2(1, 1)]:
				_check(await _jump_over(up, takeoff, offset, press_delay, parry_dir, ledge),
						"step 5: jump %+d ticks from the lunge, parry %s %d ticks later, reaches the high ledge"
						% [offset, parry_dir, press_delay])
	_check(not await _jump_over(up, takeoff, 0, -1, Vector2.DOWN, ledge), "step 5: the same jump without a parry does not reach it")

	await _check_labels()
	for spec: Array in [
		["WatchSpirit", 240.0, false, watch.global_position.x + 48.0],
		["ParrySpirit", 230.0, true, -INF],
		["LaunchSpirit", 250.0, true, launch_spot + 300.0],
		["GapSpirit", 250.0, true, far_edge + 24.0],
		["UpSpirit", 260.0, true, ledge.global_position.x],
	]:
		await _check_spirit(level.get_node("Spirits/%s" % spec[0]) as ParrySpirit, spec[1], spec[2], spec[3])

	await _reset()
	var portal := level.get_node("Exit") as LevelExit
	player.global_position = portal.global_position
	await _hold(Vector2.ZERO, 30)
	_check(portal.destination_level == null and is_instance_valid(level) and level.is_inside_tree() and not player.is_dead,
			"portal: stands at the end and leaves the player in the room while unconnected")

	await _reset()
	player.global_position = Vector2(watch.global_position.x - watch.strike_distance * 0.5, 0.0)
	var deaths_at_start := deaths
	for i in 1500:
		await _hold(Vector2.ZERO, 1)
		if hits > player.max_hp:
			break
	_check(hits > player.max_hp and deaths == deaths_at_start and player.hp == player.max_hp,
			"infinite health: %d hits in a row and HP is still %d/%d" % [hits, player.hp, player.max_hp])

	print("strike_dummy_intro_test: %s (%d failure(s))" % ["FAIL" if failures else "OK", failures])
	quit(1 if failures else 0)


## Walk toward the dummy and parry its lunge once it is close.
func _walk_and_parry(dummy: StrikeDummy, toward: Vector2) -> void:
	for i in 900:
		if dummy.phase == StrikeDummy.Phase.STRIKE and absf(dummy.global_position.x - player.global_position.x) <= 150.0:
			await _parry_lunge(dummy, toward, false)
			return
		var close: bool = absf(dummy.global_position.x - player.global_position.x) <= 200.0
		await _hold(Vector2.ZERO if close else toward, 1)


func _parry_lunge(dummy: StrikeDummy, parry_dir: Vector2, jump: bool) -> void:
	for i in 600:
		if dummy.phase == StrikeDummy.Phase.STRIKE and absf(dummy.global_position.x - player.global_position.x) <= 150.0:
			break
		await _hold(Vector2.ZERO, 1)
	player.sim_parry_dir = parry_dir
	player.sim_parry_pressed = true
	player.sim_jump_just_pressed = jump
	await _hold(Vector2.ZERO, 1)
	player.sim_parry_pressed = false
	player.sim_parry_dir = Vector2.INF
	player.sim_jump_just_pressed = false
	await _hold(Vector2.ZERO, 2)


func _on_parry_succeeded(_target: Object, _category: StringName, _direction: Vector2, _velocity: Vector2) -> void:
	parries += 1


func _on_player_damaged(_source: Object, _remaining_hp: int) -> void:
	hits += 1


func _on_player_died(_source: Object) -> void:
	deaths += 1


func _check_labels() -> void:
	await _reset()
	var room := ROOM.instantiate() as TestLevel
	var labels := room.get_node("Labels") as RevealLabels
	room.remove_child(labels)
	room.free()
	labels.reach = 100.0
	labels.fade_duration = 0.1
	labels.stagger = 0.0
	root.add_child(labels)
	var first := labels.get_node("WatchLabel") as Label
	player.global_position = Vector2(first.position.x - 120.0, 0.0)
	await _hold(Vector2.ZERO, 20)
	var hidden: bool = is_zero_approx(first.modulate.a)
	player.global_position.x = first.position.x - 80.0
	await _hold(Vector2.ZERO, 30)
	_check(hidden and is_equal_approx(first.modulate.a, 1.0) and is_zero_approx((labels.get_node("ParryLabel") as Label).modulate.a),
			"text: a label is hidden until the player reaches it, and later ones stay hidden")
	var right_wall := level.get_node("Walls/RightWall") as Node2D
	var wall_face: float = right_wall.global_position.x - (right_wall.get("size") as Vector2).x * 0.5
	var fits := true
	for label: Label in labels.get_children():
		fits = fits and label.position.x > 0.0 and label.position.x + label.get_minimum_size().x < wall_face
	_check(fits, "text: every label fits between the walls")
	labels.free()


## The spirit must do what its step asks, or it teaches a move that does not work.
func _check_spirit(spirit: ParrySpirit, watch_from: float, parries_expected: bool, goal_x: float) -> void:
	await _reset()
	player.global_position = Vector2(spirit.global_position.x - watch_from, 0.0)
	var count := spirit.parry_count
	var furthest := -INF
	var acted := false
	for i in 900:
		await _hold(Vector2.ZERO, 1)
		if spirit.state == ParrySpirit.State.ACTING:
			acted = true
			if spirit.is_on_floor():
				furthest = maxf(furthest, spirit.global_position.x)
		elif acted:
			break
	_check(acted and spirit.parry_count - count == int(parries_expected) and furthest >= goal_x,
			"%s: demonstrates its step (reaches x=%.0f)" % [spirit.name, furthest])

	await _hold(Vector2.ZERO, 90)
	player.global_position.x = spirit.global_position.x - 40.0
	await _hold(Vector2.ZERO, 40)
	_check(is_zero_approx(spirit.modulate.a), "%s: fades away when the player steps up" % spirit.name)


## Jump right off the pad `offset` ticks after the lunge starts and parry `press_delay` ticks later (never if negative).
## True if the player lands on the ledge.
func _jump_over(dummy: StrikeDummy, takeoff: Vector2, offset: int, press_delay: int, parry_dir: Vector2, ledge: Node2D) -> bool:
	await _reset()
	player.global_position = takeoff
	while dummy.phase != StrikeDummy.Phase.TELEGRAPH:
		await _hold(Vector2.ZERO, 1)
	await _hold(Vector2.ZERO, int(dummy.telegraph_duration * Engine.physics_ticks_per_second) + offset)
	for i in 200:
		player.sim_jump_just_pressed = i == 0
		player.sim_parry_pressed = i == press_delay
		player.sim_parry_dir = parry_dir if i == press_delay else Vector2.INF
		await _hold(Vector2.RIGHT, 1)
		if i > 5 and player.is_on_floor():
			return player.global_position.x >= ledge.global_position.x \
					and absf(player.global_position.y - ledge.global_position.y) < 16.0
	return false


func _reset() -> void:
	level.reset_room()
	await _hold(Vector2.ZERO, 30)
	parries = 0
	hits = 0


func _hold(dir: Vector2, ticks: int) -> void:
	player.sim_move_dir = dir
	for i in ticks:
		await physics_frame


func _check(ok: bool, what: String) -> void:
	if not ok:
		failures += 1
	print(("  ok    " if ok else "  FAIL  ") + what)
