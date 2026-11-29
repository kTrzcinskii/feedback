## Headless check of the parry results and cooldown feedback (FB202): hurt and death cues follow
## the health rules, the cooldown aura mirrors the parry state, the HUD pips track HP, and a pit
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
	await _check_aura()
	await _check_pips()
	print("parry_results_test: %s (%d failure(s))" % ["FAIL" if failures else "OK", failures])
	quit(1 if failures else 0)


## §3.6: a hit is not always a death; the cue follows the HP that is actually left.
func _check_damage_cues() -> void:
	var player := _spawn_player()
	var feedback := player.get_node("ParryFeedback")
	var feel := root.get_node("/root/GameFeel")
	var glow := feel.get_effect_material() as ShaderMaterial
	var success := feedback.get_node("SuccessSound") as AudioStreamPlayer
	var failure := feedback.get_node("FailureSound") as AudioStreamPlayer
	var hurt := feedback.get_node("HurtSound") as AudioStreamPlayer
	var death := feedback.get_node("DeathSound") as AudioStreamPlayer
	_check(hurt.stream != null and death.stream != null, "cues: hurt and death sounds are assigned")
	_check(hurt.stream != death.stream and hurt.stream != success.stream and hurt.stream != failure.stream
			and death.stream != success.stream and death.stream != failure.stream,
			"cues: hurt and death sounds are distinct from each other and from the parry cues")
	_check(feedback.global_position.is_equal_approx(player.get_parry_origin_global()),
			"feedback: cues are anchored at the body centre (parry origin), the origin of the screen effects")

	var damaged := [0]
	var died := [0]
	player.player_damaged.connect(func(_source: Object, _remaining_hp: int) -> void: damaged[0] += 1)
	player.player_died.connect(func(_source: Object) -> void: died[0] += 1)

	player.take_damage(1, null)
	await _frames(2)
	_check(player.hp == player.max_hp - 1 and not player.is_dead,
			"hurt: a hit is not a death (HP %d/%d)" % [player.hp, player.max_hp])
	_check(hurt.playing and not death.playing, "hurt: plays the hurt sound, not the death sound")
	_check(feel.is_effect_visible() and glow.get_shader_parameter("edge_strength") > 0.0,
			"hurt: shows the screen tint")
	_check(damaged[0] == 1 and died[0] == 0, "hurt: reports damage once and no death")

	player.take_damage(1, null)
	_check(damaged[0] == 1 and player.hp == player.max_hp - 1, "invulnerable: an ignored hit produces no cue")

	player.reset_player_state(Vector2.ZERO)
	_check(not hurt.playing and not death.playing and not feel.is_effect_visible(),
			"reset: stops the cues and clears the screen effect")

	player.take_damage(player.max_hp, null, true)
	await _frames(2)
	_check(player.is_dead and died[0] == 1, "death: a lethal hit kills")
	_check(death.playing and not hurt.playing, "death: plays the death sound only")
	_check(feel.is_effect_visible() and glow.get_shader_parameter("edge_reach") == feel.death_edge_reach,
			"death: shows the death tint")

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


## The aura decides what to show straight from the player's state (ParryAura.get_display).
func _check_aura() -> void:
	var player := _spawn_player()
	await _ticks(1)
	var aura := player.get_node("ParryAura") as ParryAura
	_check(aura != null and aura.material is ShaderMaterial, "aura: the player scene has a shader aura")
	if aura == null or not (aura.material is ShaderMaterial):
		await _free(player)
		return
	var glow: ShaderMaterial = aura.material
	await _frames(2)
	_check(aura.get_display().is_empty() and glow.get_shader_parameter("strength") == 0.0,
			"aura: nothing is shown while ready")

	# Missed parry: the glow follows the long cooldown and fades out.
	await _press_parry(player)
	_check(aura.get_display().get("state") == ParryAura.STATE_ACTIVE, "aura: flares while the parry window is open")
	var miss := await _track_aura(player, aura, player.parry_cooldown)
	_check(miss["saw_cooldown"] and miss["matched"], "aura: every tick of a missed parry shows the state the player is actually in")
	_check(miss["glow_first"] > miss["glow_last"], "aura: the miss glow fades with the cooldown (%.2f -> %.2f strength, progress %.2f -> %.2f)"
			% [miss["glow_first"], miss["glow_last"], miss["first_progress"], miss["last_progress"]])
	await _frames(2)
	_check(aura.get_display().is_empty() and glow.get_shader_parameter("strength") == 0.0,
			"aura: nothing is shown once the miss cooldown is over")

	# Successful parry: the same glow over the short cooldown.
	player.reset_player_state(Vector2.ZERO)
	var projectile := _projectile_at(player)
	root.add_child(projectile)
	await _press_parry(player)
	_check(projectile.is_reflected and aura.get_display().get("state") == ParryAura.STATE_ACTIVE,
			"aura: flares while a successful parry's window is still open")
	var success := await _track_aura(player, aura, player.parry_success_cooldown)
	_check(success["saw_cooldown"] and success["matched"], "aura: every tick of a successful parry shows the state the player is actually in")
	_check(success["cooldown_ticks"] < miss["cooldown_ticks"], "aura: the success glow fades sooner than the miss glow (%d < %d ticks)"
			% [success["cooldown_ticks"], miss["cooldown_ticks"]])
	await _frames(2)
	_check(aura.get_display().is_empty() and glow.get_shader_parameter("strength") == 0.0,
			"aura: nothing is shown once the success cooldown is over")
	projectile.queue_free()

	player.take_damage(player.max_hp, null, true)
	_check(player.is_dead and aura.get_display().is_empty(), "aura: nothing to show while dead")
	await _free(player)


## Samples the aura every tick until the parry is ready again, comparing it with the player's
## state and with the progress computed from the cooldown duration this cycle should have.
func _track_aura(player: PlayerCharacter, aura: ParryAura, cooldown_duration: float) -> Dictionary:
	var saw_cooldown := false
	var cooldown_ticks := 0
	var first_progress := -1.0
	var last_progress := -1.0
	var glow_first := -1.0
	var glow_last := -1.0
	var matched := true
	var glow: ShaderMaterial = aura.material
	for i in _ticks_for(player.parry_active_duration + cooldown_duration) + 6:
		await physics_frame
		var display := aura.get_display()
		if player.is_parry_on_cooldown():
			saw_cooldown = true
			cooldown_ticks += 1
			var progress: float = display.get("progress", -1.0)
			var expected: float = clampf(1.0 - player.parry_timer / cooldown_duration, 0.0, 1.0)
			if display.get("state") != ParryAura.STATE_COOLDOWN or absf(progress - expected) > 1e-6:
				matched = false
			if first_progress < 0.0:
				first_progress = progress
			if progress > last_progress:
				last_progress = progress
			# The shader uniform is refreshed in _process, so give it a frame.
			await process_frame
			var strength: float = glow.get_shader_parameter("strength")
			if strength <= 0.0:
				matched = false
			if glow_first < 0.0:
				glow_first = strength
			glow_last = strength
		elif player.is_parry_active():
			if display.get("state") != ParryAura.STATE_ACTIVE:
				matched = false
		else:
			if not display.is_empty():
				matched = false
			if saw_cooldown:
				break
	return {"saw_cooldown": saw_cooldown, "cooldown_ticks": cooldown_ticks, "matched": matched,
			"first_progress": first_progress, "last_progress": last_progress,
			"glow_first": glow_first, "glow_last": glow_last}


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
	await _press_parry(player)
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


## Presses parry for the player to process, whatever frame phase the caller is in.
## (physics_frame is emitted before _physics_process, so a single await can land too early.)
func _press_parry(player: PlayerCharacter) -> void:
	player.sim_parry_pressed = true
	await physics_frame
	await physics_frame
	player.sim_parry_pressed = false


func _ticks(count: int) -> void:
	for i in count:
		await physics_frame


func _frames(count: int) -> void:
	for i in count:
		await process_frame


func _free(node: Node) -> void:
	node.queue_free()
	await process_frame


func _check(ok: bool, what: String) -> void:
	if not ok:
		failures += 1
	print(("  ok    " if ok else "  FAIL  ") + what)
