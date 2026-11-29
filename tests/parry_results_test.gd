## Headless check of the parry results and cooldown feedback (FB202): hurt and death cues follow
## the health rules, the readiness ring mirrors the parry state, the HUD pips track HP, and a pit
## fall gets the same death cue as any other death.
## Run: godot --headless --path . --import && godot --headless --path . -s res://tests/parry_results_test.gd
extends SceneTree

const PLAYER := preload("res://scenes/character.tscn")
const ROOM := preload("res://scenes/levels/collision_test_room.tscn")

var failures: int = 0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	await _check_damage_cues()
	await _check_parry_cycle()
	await _check_ring()
	await _check_pips()
	print("parry_results_test: %s (%d failure(s))" % ["FAIL" if failures else "OK", failures])
	quit(1 if failures else 0)


## §3.6: a hit is not always a death; the cue follows the HP that is actually left.
func _check_damage_cues() -> void:
	var player := _spawn_player()
	var feedback := player.get_node("ParryFeedback")
	var success := feedback.get_node("SuccessSound") as AudioStreamPlayer
	var failure := feedback.get_node("FailureSound") as AudioStreamPlayer
	var hurt := feedback.get_node("HurtSound") as AudioStreamPlayer
	var death := feedback.get_node("DeathSound") as AudioStreamPlayer
	_check(hurt.stream != null and death.stream != null, "cues: hurt and death sounds are assigned")
	_check(hurt.stream != death.stream and hurt.stream != success.stream and hurt.stream != failure.stream
			and death.stream != success.stream and death.stream != failure.stream,
			"cues: hurt and death sounds are distinct from each other and from the parry cues")
	_check(feedback.global_position.is_equal_approx(player.get_parry_origin_global()),
			"feedback: cues are anchored at the body centre (parry origin), so the flash rings the body")

	var damaged := [0]
	var died := [0]
	player.player_damaged.connect(func(_source: Object, _remaining_hp: int) -> void: damaged[0] += 1)
	player.player_died.connect(func(_source: Object) -> void: died[0] += 1)

	player.take_damage(1, null)
	_check(player.hp == player.max_hp - 1 and not player.is_dead,
			"hurt: a hit is not a death (HP %d/%d)" % [player.hp, player.max_hp])
	_check(hurt.playing and not death.playing, "hurt: plays the hurt sound, not the death sound")
	_check(feedback._flash_timer > 0.0, "hurt: shows the flash ring")
	_check(damaged[0] == 1 and died[0] == 0, "hurt: reports damage once and no death")

	player.take_damage(1, null)
	_check(damaged[0] == 1 and player.hp == player.max_hp - 1, "invulnerable: an ignored hit produces no cue")

	player.reset_player_state(Vector2.ZERO)
	_check(not hurt.playing and not death.playing and feedback._flash_timer == 0.0,
			"reset: stops the cues and clears the flash")

	player.take_damage(player.max_hp, null, true)
	_check(player.is_dead and died[0] == 1, "death: a lethal hit kills")
	_check(death.playing and not hurt.playing, "death: plays the death sound only")
	_check(feedback._flash_timer > 0.0, "death: shows the flash ring")

	player.reset_player_state(Vector2.ZERO)
	var damaged_before: int = damaged[0]
	player.take_damage(player.max_hp - 1, null, true)
	player.invulnerability_timer = 0.0
	player.take_damage(1, null)
	_check(player.is_dead and died[0] == 2 and death.playing and damaged[0] == damaged_before + 2,
			"death: the last HP is a death, with both hits still reported as damage")
	await _free(player)


## §2.4: a successful parry (attack or surface) gets the short cooldown, a missed one the full cooldown.
func _check_parry_cycle() -> void:
	var player := _spawn_player()
	await _ticks(2)
	_check(player.parry_state == PlayerCharacter.ParryState.IDLE and not player.is_parry_active()
			and not player.is_parry_on_cooldown(), "ready: starts idle")
	_check(player.parry_cooldown > player.parry_success_cooldown, "design: a miss cools down longer than a success (%.2f s > %.2f s)"
			% [player.parry_cooldown, player.parry_success_cooldown])
	var expected_active: int = _ticks_for(player.parry_active_duration)
	var expected_miss: int = _ticks_for(player.parry_cooldown)
	var expected_success: int = _ticks_for(player.parry_success_cooldown)

	# Missed parry: nothing is in range, so the window ends without a success.
	var miss := await _measure_parry_cycle(player)
	_check(absi(miss["active"] - expected_active) <= 1, "miss: active for %d ticks (~%.2f s)" % [miss["active"], player.parry_active_duration])
	_check(absi(miss["cooldown"] - expected_miss) <= 1, "miss: cooldown for %d ticks (~%.2f s)" % [miss["cooldown"], player.parry_cooldown])
	_check(miss["ready"], "miss: ready again afterwards")
	_check(_climbs(miss["progress"]), "miss: cooldown progress climbs from %.2f to %.2f across %d ticks"
			% [miss["progress"][0], miss["progress"][miss["progress"].size() - 1], miss["progress"].size()])

	# Holding the button never re-parries; the parry is ready again while the button is still held.
	player.reset_player_state(Vector2.ZERO)
	player.sim_parry_pressed = true
	await _ticks(expected_active + expected_miss + 6)
	_check(player.parry_state == PlayerCharacter.ParryState.IDLE, "hold: no automatic re-parry, ready again while held")
	player.sim_parry_pressed = false

	# Successful attack parry: the short cooldown replaces the old instant reset.
	player.reset_player_state(Vector2.ZERO)
	var projectile := _projectile_at(player)
	var attack := await _measure_parry_cycle(player, func() -> void: root.add_child(projectile))
	_check(projectile.is_reflected, "attack parry: the projectile is reflected")
	_check(absi(attack["cooldown"] - expected_success) <= 1, "attack parry: success cooldown for %d ticks (~%.2f s), shorter than a miss"
			% [attack["cooldown"], player.parry_success_cooldown])
	_check(attack["ready"], "attack parry: ready again afterwards")
	projectile.queue_free()
	await _free(player)

	# Successful surface parry (the room's left wall) gets the same short cooldown.
	var level := ROOM.instantiate() as TestLevel
	root.add_child(level)
	var wall_player := level.get_node("CharacterBody2D") as PlayerCharacter
	wall_player.use_simulated_input = true
	wall_player.reset_player_state(Vector2(24.0, 8.0))
	await _ticks(3)
	var categories: Array = []
	wall_player.parry_succeeded.connect(func(_t: Object, category: StringName, _d: Vector2, _v: Vector2) -> void: categories.append(category))
	wall_player.sim_parry_dir = Vector2.LEFT
	var surface := await _measure_parry_cycle(wall_player)
	wall_player.sim_parry_dir = Vector2.INF
	_check(categories == [&"surface"], "surface parry: parrying the wall succeeds (%s)" % [categories])
	_check(absi(surface["cooldown"] - expected_success) <= 1, "surface parry: success cooldown for %d ticks (~%.2f s), same as an attack parry"
			% [surface["cooldown"], wall_player.parry_success_cooldown])
	level.queue_free()
	await process_frame


## The ring decides what to show straight from the player's state (ParryReadinessIndicator.get_ring_display).
func _check_ring() -> void:
	var player := _spawn_player()
	await _ticks(1)
	var ring := player.get_node("ParryReadinessIndicator") as ParryReadinessIndicator
	_check(ring != null, "ring: the player scene has a readiness indicator")
	if ring == null:
		await _free(player)
		return
	_check(ring.get_ring_display().get("state") == ParryReadinessIndicator.STATE_READY, "ring: ready at the start")

	# Missed parry: the ring follows the long cooldown.
	player.sim_parry_pressed = true
	await _ticks(1)
	player.sim_parry_pressed = false
	_check(ring.get_ring_display().get("state") == ParryReadinessIndicator.STATE_ACTIVE,
			"ring: active while the parry window is open")
	var miss := await _track_ring(player, ring, player.parry_cooldown)
	_check(miss["saw_cooldown"] and miss["matched"], "ring: every tick of a missed parry shows the state the player is actually in")
	_check(miss["advanced"] and miss["last_progress"] > 0.85, "ring: miss progress follows the parry timer (%.2f -> %.2f)"
			% [miss["first_progress"], miss["last_progress"]])
	_check(ring.get_ring_display().get("state") == ParryReadinessIndicator.STATE_READY, "ring: ready again after the miss cooldown")

	# Successful parry: the same cooldown ring over the short duration.
	player.reset_player_state(Vector2.ZERO)
	var projectile := _projectile_at(player)
	root.add_child(projectile)
	player.sim_parry_pressed = true
	await _ticks(1)
	player.sim_parry_pressed = false
	_check(projectile.is_reflected and ring.get_ring_display().get("state") == ParryReadinessIndicator.STATE_ACTIVE,
			"ring: active while a successful parry's window is still open")
	var success := await _track_ring(player, ring, player.parry_success_cooldown)
	_check(success["saw_cooldown"] and success["matched"], "ring: every tick of a successful parry shows the state the player is actually in")
	_check(success["cooldown_ticks"] < miss["cooldown_ticks"], "ring: the success cooldown is shorter than the miss cooldown (%d < %d ticks)"
			% [success["cooldown_ticks"], miss["cooldown_ticks"]])
	_check(ring.get_ring_display().get("state") == ParryReadinessIndicator.STATE_READY, "ring: ready again after the success cooldown")
	projectile.queue_free()

	player.take_damage(player.max_hp, null, true)
	_check(player.is_dead and ring.get_ring_display().is_empty(), "ring: nothing to show while dead")
	await _free(player)


## Samples the ring every tick until the parry is ready again, comparing it with the player's
## state and with the progress computed from the cooldown duration this cycle should have.
func _track_ring(player: PlayerCharacter, ring: ParryReadinessIndicator, cooldown_duration: float) -> Dictionary:
	var saw_cooldown := false
	var cooldown_ticks := 0
	var first_progress := -1.0
	var last_progress := -1.0
	var advanced := false
	var matched := true
	for i in _ticks_for(player.parry_active_duration + cooldown_duration) + 6:
		await physics_frame
		var display := ring.get_ring_display()
		if player.is_parry_on_cooldown():
			saw_cooldown = true
			cooldown_ticks += 1
			var progress: float = display.get("progress", -1.0)
			var expected: float = clampf(1.0 - player.parry_timer / cooldown_duration, 0.0, 1.0)
			if display.get("state") != ParryReadinessIndicator.STATE_COOLDOWN or absf(progress - expected) > 1e-6:
				matched = false
			if first_progress < 0.0:
				first_progress = progress
			if progress > last_progress:
				advanced = true
			last_progress = progress
		elif player.is_parry_active():
			if display.get("state") != ParryReadinessIndicator.STATE_ACTIVE:
				matched = false
		else:
			if display.get("state") != ParryReadinessIndicator.STATE_READY:
				matched = false
			if saw_cooldown:
				break
	return {"saw_cooldown": saw_cooldown, "cooldown_ticks": cooldown_ticks, "matched": matched,
			"advanced": advanced, "first_progress": first_progress, "last_progress": last_progress}


## HUD pips (TestLevel) follow HP, blink on the lost pip, and never outlive a reset.
func _check_pips() -> void:
	var level := ROOM.instantiate() as TestLevel
	root.add_child(level)
	await _ticks(2)
	var player := level.get_node("CharacterBody2D") as PlayerCharacter
	var pips: Array = level._hp_pips
	var death := player.get_node("ParryFeedback/DeathSound") as AudioStreamPlayer
	_check(pips.size() == player.max_hp, "pips: one pip per HP (%d)" % pips.size())
	_check(_all_pips(pips, level._PIP_FULL_COLOR), "pips: all full at the start")

	player.take_damage(1, null)
	await _ticks(1)
	_check(pips[0].color == level._PIP_FULL_COLOR and pips[1].color == level._PIP_FULL_COLOR,
			"pips: the remaining HP stays full")
	_check(level._pip_flash_index == player.hp and pips[player.hp].color != level._PIP_EMPTY_COLOR,
			"pips: the lost pip blinks")
	level._pip_flash_timer = 0.0
	level._pip_flash_index = -1
	level._update_hud()
	_check(pips[player.hp].color == level._PIP_EMPTY_COLOR, "pips: the lost pip goes empty after the blink")

	player.invulnerability_timer = 0.0
	player.take_damage(player.max_hp, null, true)
	await _ticks(2)
	_check(player.is_dead and level._reset_pending, "death: waits out the reset delay before respawning")
	await _wait_for_reset(level)
	_check(not player.is_dead and player.hp == player.max_hp, "reset: respawns with full HP")
	_check(_all_pips(pips, level._PIP_FULL_COLOR), "pips: all full after the respawn")
	_check(level._pip_flash_index == -1 and level._pip_flash_timer == 0.0, "pips: no blink outlives the respawn")

	player.take_damage(1, null, true)
	await _ticks(1)
	_check(level._pip_flash_index == player.hp, "pips: a hit starts a blink")
	level.reset_room()
	_check(level._pip_flash_index == -1 and level._pip_flash_timer == 0.0, "reset: a manual reset clears the blink")
	await _ticks(1)
	_check(_all_pips(pips, level._PIP_FULL_COLOR), "reset: all pips full after a manual reset")

	# Pit fall: the death cue plays and the reset follows after the regular delay.
	await _ticks(5)
	player.global_position = Vector2(120.0, level.fall_limit_y + 50.0)
	await _ticks(1)
	_check(player.is_dead and level._reset_pending, "pit: a fall kills and schedules the reset")
	_check(death.playing, "pit: the death sound plays instead of being cut off")
	await _wait_for_reset(level)
	_check(not player.is_dead and player.hp == player.max_hp
			and player.global_position.distance_to(level._initial_spawn_pos) < 10.0,
			"pit: respawns at the start with full HP")
	level.queue_free()
	await process_frame


func _spawn_player() -> PlayerCharacter:
	var player := PLAYER.instantiate() as PlayerCharacter
	player.use_simulated_input = true
	player.gravity_ch = 0.0
	root.add_child(player)
	return player


## Presses parry for one tick (after an optional prepare step) and counts the ticks spent
## ACTIVE and COOLDOWN until the parry is ready again.
func _measure_parry_cycle(player: PlayerCharacter, prepare: Callable = Callable()) -> Dictionary:
	if prepare.is_valid():
		prepare.call()
	player.sim_parry_pressed = true
	await _ticks(1)
	player.sim_parry_pressed = false
	var counts := {PlayerCharacter.ParryState.IDLE: 0, PlayerCharacter.ParryState.ACTIVE: 0,
			PlayerCharacter.ParryState.COOLDOWN: 0}
	var progress: Array[float] = []
	for i in _ticks_for(player.parry_active_duration + player.parry_cooldown) + 6:
		counts[player.parry_state] += 1
		if player.is_parry_on_cooldown():
			progress.append(player.get_cooldown_progress())
		elif counts[PlayerCharacter.ParryState.COOLDOWN] > 0:
			break
		await physics_frame
	return {"active": counts[PlayerCharacter.ParryState.ACTIVE], "cooldown": counts[PlayerCharacter.ParryState.COOLDOWN],
			"progress": progress, "ready": player.parry_state == PlayerCharacter.ParryState.IDLE}


## An un-parried shot arriving from the player's right, not yet added to the tree.
func _projectile_at(player: PlayerCharacter) -> ParryableProjectile:
	var projectile := ParryableProjectile.new()
	projectile.position = player.get_parry_origin_global() + Vector2(30.0, 0.0)
	projectile.direction = Vector2.LEFT
	projectile.die_on_world_contact = false
	return projectile


func _ticks_for(seconds: float) -> int:
	return int(round(seconds * Engine.physics_ticks_per_second))


func _climbs(progress: Array) -> bool:
	if progress.is_empty() or progress[0] > 0.2 or progress[progress.size() - 1] < 0.85:
		return false
	for i in range(1, progress.size()):
		if progress[i] < progress[i - 1]:
			return false
	return true


func _all_pips(pips: Array, color: Color) -> bool:
	for pip in pips:
		if (pip as ColorRect).color != color:
			return false
	return not pips.is_empty()


func _wait_for_reset(level: TestLevel) -> void:
	for i in 90:
		await physics_frame
		if not level._reset_pending:
			return


func _ticks(count: int) -> void:
	for i in count:
		await physics_frame


func _free(node: Node) -> void:
	node.queue_free()
	await process_frame


func _check(ok: bool, what: String) -> void:
	if not ok:
		failures += 1
	print(("  ok    " if ok else "  FAIL  ") + what)
