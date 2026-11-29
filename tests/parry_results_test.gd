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


## §2.4: the ring reads the state machine, so the cycle it displays is checked tick by tick.
func _check_parry_cycle() -> void:
	var player := _spawn_player()
	await _ticks(2)
	_check(player.parry_state == PlayerCharacter.ParryState.IDLE and not player.is_parry_active()
			and not player.is_parry_on_cooldown(), "ready: starts idle")

	player.sim_parry_pressed = true
	await _ticks(1)
	player.sim_parry_pressed = false
	var counts := {PlayerCharacter.ParryState.IDLE: 0, PlayerCharacter.ParryState.ACTIVE: 0,
			PlayerCharacter.ParryState.COOLDOWN: 0}
	var progress: Array[float] = []
	for i in 40:
		counts[player.parry_state] += 1
		if player.is_parry_on_cooldown():
			progress.append(clampf(1.0 - player.parry_timer / player.parry_cooldown, 0.0, 1.0))
		await physics_frame
	var active_ticks: int = counts[PlayerCharacter.ParryState.ACTIVE]
	var cooldown_ticks: int = counts[PlayerCharacter.ParryState.COOLDOWN]
	_check(active_ticks >= 11 and active_ticks <= 13, "cycle: active for %d ticks (~%.2f s)" % [active_ticks, player.parry_active_duration])
	_check(cooldown_ticks >= 11 and cooldown_ticks <= 13, "cycle: cooldown for %d ticks (~%.2f s)" % [cooldown_ticks, player.parry_cooldown])
	_check(player.parry_state == PlayerCharacter.ParryState.IDLE, "cycle: back to ready afterwards")
	var climbs: bool = progress.size() == cooldown_ticks and progress[0] < 0.2 and progress[progress.size() - 1] > 0.85
	for i in range(1, progress.size()):
		if progress[i] < progress[i - 1]:
			climbs = false
	_check(climbs, "cooldown: progress climbs from %.2f to %.2f across %d ticks" % [progress[0], progress[progress.size() - 1], progress.size()])

	# Holding the button never re-parries; the parry is ready again while the button is still held.
	player.reset_player_state(Vector2.ZERO)
	player.sim_parry_pressed = true
	await _ticks(40)
	_check(player.parry_state == PlayerCharacter.ParryState.IDLE, "hold: no automatic re-parry, ready again while held")
	player.sim_parry_pressed = false

	# A successful attack parry resets the cooldown: active, then straight back to ready.
	player.reset_player_state(Vector2.ZERO)
	var saw := {PlayerCharacter.ParryState.ACTIVE: false, PlayerCharacter.ParryState.COOLDOWN: false}
	player.sim_parry_pressed = true
	var projectile := ParryableProjectile.new()
	projectile.position = player.get_parry_origin_global() + Vector2(30.0, 0.0)
	projectile.direction = Vector2.LEFT
	projectile.die_on_world_contact = false
	root.add_child(projectile)
	await _ticks(1)
	player.sim_parry_pressed = false
	for i in 30:
		await physics_frame
		saw[player.parry_state] = true
	_check(saw[PlayerCharacter.ParryState.ACTIVE] and not saw[PlayerCharacter.ParryState.COOLDOWN]
			and player.parry_state == PlayerCharacter.ParryState.IDLE,
			"attack parry: the cooldown reset skips the cooldown entirely")
	projectile.queue_free()
	await _free(player)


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

	player.sim_parry_pressed = true
	await _ticks(1)
	player.sim_parry_pressed = false
	_check(ring.get_ring_display().get("state") == ParryReadinessIndicator.STATE_ACTIVE,
			"ring: active while the parry window is open")

	var saw_cooldown := false
	var first_progress := -1.0
	var last_progress := -1.0
	var advanced := false
	var matched := true
	for i in 30:
		await physics_frame
		var display := ring.get_ring_display()
		if player.is_parry_on_cooldown():
			saw_cooldown = true
			var progress: float = display.get("progress", -1.0)
			var expected: float = clampf(1.0 - player.parry_timer / player.parry_cooldown, 0.0, 1.0)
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
		elif display.get("state") != ParryReadinessIndicator.STATE_READY:
			matched = false
	_check(saw_cooldown and matched, "ring: every tick shows the state the player is actually in")
	_check(advanced, "ring: cooldown progress follows the parry timer (%.2f -> %.2f)" % [first_progress, last_progress])
	_check(ring.get_ring_display().get("state") == ParryReadinessIndicator.STATE_READY, "ring: ready again after the cooldown")

	player.take_damage(player.max_hp, null, true)
	_check(player.is_dead and ring.get_ring_display().is_empty(), "ring: nothing to show while dead")
	await _free(player)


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
