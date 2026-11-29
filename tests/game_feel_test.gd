## Headless check of the GameFeel autoload: the camera shake settles back to rest, the parry
## screen effect and the damage tints show and expire, and the player's cues drive them end to end.
## Run: godot --headless --path . --import && godot --headless --path . -s res://tests/game_feel_test.gd
extends SceneTree

const ROOM := preload("res://scenes/levels/collision_test_room.tscn")

var failures: int = 0
var feel: Node
var material: ShaderMaterial


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	feel = root.get_node("/root/GameFeel")
	material = feel.get_effect_material()
	_check(material != null and material.shader != null, "autoload: provides the screen effect material")
	_check(not feel.is_effect_visible() and feel.get_trauma() == 0.0, "autoload: idle at the start")

	var level := ROOM.instantiate() as TestLevel
	root.add_child(level)
	await _frames(3)
	var player := level.get_node("CharacterBody2D") as PlayerCharacter
	player.use_simulated_input = true
	var camera := player.get_node("Camera2D") as Camera2D
	var rest_offset: Vector2 = camera.offset
	var rest_rotation: float = camera.rotation

	# Camera shake
	feel.shake(0.8)
	var jittered := 0
	for i in 20:
		await _frames(1)
		if camera.offset != rest_offset or camera.rotation != rest_rotation:
			jittered += 1
	_check(jittered >= 5, "shake: the camera jitters while the trauma lasts (%d of 20 frames)" % jittered)
	await create_timer(1.0).timeout
	_check(camera.offset == rest_offset and camera.rotation == rest_rotation,
			"shake: settles back exactly to rest (offset %s)" % camera.offset)
	_check(feel.get_trauma() == 0.0, "shake: trauma decays to zero")

	# Parry impact
	feel.parry_impact(Vector2(320.0, 180.0), 0.45, &"projectile")
	_check(is_equal_approx(feel.get_trauma(), feel.attack_parry_shake), "impact: an attack parry adds its shake")
	await _frames(2)
	_check(feel.is_effect_visible(), "impact: the screen effect is shown")
	_check(material.get_shader_parameter("impact_strength") == 1.0, "impact: starts at full strength")
	var expected_center: Vector2 = Vector2(320.0, 180.0) / root.get_visible_rect().size
	_check((material.get_shader_parameter("impact_center") as Vector2).is_equal_approx(expected_center),
			"impact: centred on the parry point in viewport space")
	var early: float = material.get_shader_parameter("impact_progress")
	await create_timer(0.1).timeout
	_check(material.get_shader_parameter("impact_progress") > early, "impact: the shockwave expands over time")
	await create_timer(0.45).timeout
	_check(not feel.is_effect_visible(), "impact: hides once its duration is over")
	_check(material.get_shader_parameter("impact_strength") == 0.0, "impact: strength is reset when hidden")

	# Surface parries shake less than attack parries
	feel.clear()
	feel.parry_impact(Vector2.ZERO, 0.3, &"surface")
	_check(is_equal_approx(feel.get_trauma(), feel.surface_parry_shake)
			and feel.surface_parry_shake < feel.attack_parry_shake,
			"impact: a surface parry shakes less than an attack parry")
	feel.clear()

	# Damage tints
	feel.hurt()
	await _frames(2)
	_check(feel.is_effect_visible() and material.get_shader_parameter("edge_strength") > 0.8, "hurt: shows the edge tint")
	_check(material.get_shader_parameter("edge_reach") == feel.hurt_edge_reach, "hurt: the tint stays near the edges")
	await create_timer(feel.hurt_duration + 0.15).timeout
	_check(not feel.is_effect_visible(), "hurt: the tint fades out")
	feel.death()
	await _frames(2)
	_check(feel.is_effect_visible() and material.get_shader_parameter("edge_reach") == feel.death_edge_reach
			and material.get_shader_parameter("edge_reach") > feel.hurt_edge_reach,
			"death: the tint reaches further in than hurt")
	feel.clear()
	_check(not feel.is_effect_visible() and feel.get_trauma() == 0.0 and camera.offset == rest_offset,
			"clear: hides the effect and settles the camera")

	# End to end through the player's cues
	player.reset_player_state(Vector2(120.0, 8.0))
	await _frames(2)
	player.take_damage(1, null)
	await _frames(2)
	_check(feel.is_effect_visible() and material.get_shader_parameter("edge_reach") == feel.hurt_edge_reach,
			"player: taking damage shows the hurt tint")
	player.reset_player_state(Vector2.ZERO)
	_check(not feel.is_effect_visible(), "player: a room reset clears the screen effect")

	var projectile := ParryableProjectile.new()
	projectile.position = player.get_parry_origin_global() + Vector2(30.0, 0.0)
	projectile.direction = Vector2.LEFT
	projectile.die_on_world_contact = false
	root.add_child(projectile)
	var feedback := player.get_node("ParryFeedback") as Node2D
	# The shake moves the camera right after the parry, so the reference position has to be
	# captured in the same tick as the parry itself.
	var impact_uv := [Vector2.INF]
	player.parry_succeeded.connect(func(_t: Object, _c: StringName, _d: Vector2, _v: Vector2) -> void:
		impact_uv[0] = (player.get_viewport().get_canvas_transform() * feedback.global_position) / root.get_visible_rect().size)
	# physics_frame is emitted before _physics_process, so wait two frames for a processed press.
	player.sim_parry_pressed = true
	await _ticks(2)
	player.sim_parry_pressed = false
	await _frames(2)
	_check(projectile.is_reflected and feel.is_effect_visible()
			and material.get_shader_parameter("impact_strength") == 1.0,
			"player: a parried projectile shows the impact effect")
	var center: Vector2 = material.get_shader_parameter("impact_center")
	_check(impact_uv[0].is_finite() and center.distance_to(impact_uv[0]) < 1e-4,
			"player: the impact is centred on the parry origin (%s vs %s)" % [center, impact_uv[0]])
	_check(feel.get_trauma() > 0.3, "player: a parried projectile shakes the camera")

	# Nothing outlives the cooldown: the screen effect and the burst end when the parry is ready.
	# (The effect runs on continuous time and the parry state on physics ticks, so it may end up
	# to one tick early; what matters is that nothing is left once the parry is ready.)
	var burst := feedback.get_node("SuccessBurst") as AnimatedSprite2D
	var saw_cooldown_with_effect := false
	for i in 120:
		await physics_frame
		if player.parry_state == PlayerCharacter.ParryState.IDLE:
			break
		if player.is_parry_on_cooldown():
			saw_cooldown_with_effect = saw_cooldown_with_effect or feel.is_effect_visible() or burst.visible
	await _frames(3)
	_check(player.parry_state == PlayerCharacter.ParryState.IDLE, "sync: the parry becomes ready again")
	_check(saw_cooldown_with_effect, "sync: the effect and the burst are still running during the cooldown")
	_check(not feel.is_effect_visible() and not burst.visible and not burst.is_playing(),
			"sync: the effect and the burst are gone by the time the parry is ready")
	var aura := player.get_node("ParryAura") as ParryAura
	_check(aura.get_display().is_empty(), "sync: the aura is gone by the time the parry is ready")
	projectile.queue_free()
	feel.clear()
	level.queue_free()
	await process_frame
	# Let the audio mixer release the still-playing parry cue before the headless process exits
	# (same workaround as parry_feedback_test).
	await create_timer(0.2).timeout

	print("game_feel_test: %s (%d failure(s))" % ["FAIL" if failures else "OK", failures])
	quit(1 if failures else 0)


func _frames(count: int) -> void:
	for i in count:
		await process_frame


func _ticks(count: int) -> void:
	for i in count:
		await physics_frame


func _check(ok: bool, what: String) -> void:
	if not ok:
		failures += 1
	print(("  ok    " if ok else "  FAIL  ") + what)
