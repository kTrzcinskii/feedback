class_name StrikeDummy
extends Area2D

enum Phase { REST, TELEGRAPH, STRIKE, RECOVER }

@export_group("Strike Cycle")
@export var rest_duration: float = 1.2
@export var telegraph_duration: float = 0.8
@export var recover_duration: float = 1.0
@export var strike_direction: Vector2 = Vector2.RIGHT
@export var strike_distance: float = 288.0
@export var strike_speed: float = 1440.0

@export_group("Combat")
## Impulse granted to the player on parry in CH/s; below 0 uses the player default
@export var impulse_override_ch: float = -1.0
@export var hit_radius: float = 24.0:
	set(value):
		hit_radius = maxf(8.0, value)
		_update_collision_shape()

const _RAM: Texture2D = preload("res://assets/enemies/battering-ram.svg")
const _CART: Texture2D = preload("res://assets/enemies/ram-cart.svg")
const _CRADLE: Texture2D = preload("res://assets/enemies/ram-mortar.svg")
## Sits the ram back on its cart, so its face rather than its log fills the hit area
const _CART_SETBACK: float = 14.0
const _WINDUP_PULL: float = 6.0
## Mid-tone of the art; tints are divided by it so the ram shows the phase colour
const _PLATE_COLOR: Color = Color("66707a")
const _BODY_COLOR_TELEGRAPH: Color = Color(1.0, 0.62, 0.28, 1.0)
const _BODY_COLOR_STRIKE: Color = Color(0.95, 0.25, 0.3, 1.0)
const _BODY_COLOR_RECOVER: Color = Color(0.3, 0.32, 0.38, 1.0)
const _PATH_COLOR: Color = Color(0.55, 0.62, 0.72, 0.5)
const _BODY_SIZE: float = 48.0

var phase: Phase = Phase.REST
var phase_timer: float = 0.0
var prev_global_position: Vector2 = Vector2.ZERO

var _origin: Vector2 = Vector2.ZERO
var _dir_norm: Vector2 = Vector2.RIGHT
var _strike_start: Vector2 = Vector2.ZERO
var _strike_travel: float = 0.0
var _collision: CollisionShape2D = null


func _ready() -> void:
	add_to_group("parryable_attacks")
	add_to_group("resettable")
	monitoring = false
	monitorable = false
	_origin = global_position
	prev_global_position = global_position
	_dir_norm = strike_direction.normalized() if strike_direction.length_squared() > 1e-6 else Vector2.RIGHT
	_strike_travel = 0.0
	_collision = CollisionShape2D.new()
	_collision.name = "CollisionShape2D"
	add_child(_collision)
	_update_collision_shape()
	queue_redraw()


func _physics_process(delta: float) -> void:
	prev_global_position = global_position
	phase_timer += delta

	match phase:
		Phase.REST:
			if phase_timer >= rest_duration:
				_enter_phase(Phase.TELEGRAPH)
		Phase.TELEGRAPH:
			if phase_timer >= telegraph_duration:
				_strike_start = global_position
				_strike_travel = 0.0
				_enter_phase(Phase.STRIKE)
		Phase.STRIKE:
			# Recover one tick after arriving, so the player (who runs first) still sees the final segment
			if _strike_travel >= strike_distance:
				_enter_phase(Phase.RECOVER)
			else:
				_strike_travel = minf(_strike_travel + strike_speed * delta, strike_distance)
				global_position = _strike_start + _dir_norm * _strike_travel
		Phase.RECOVER:
			global_position = global_position.lerp(_origin, clampf(delta * 6.0, 0.0, 1.0))
			if phase_timer >= recover_duration:
				global_position = _origin
				_enter_phase(Phase.REST)

	queue_redraw()


func is_attack_active() -> bool:
	return phase == Phase.STRIKE


func get_attack_category() -> StringName:
	return &"physical"


func get_impulse_direction() -> Vector2:
	return _dir_norm


func get_hit_radius() -> float:
	return hit_radius


func can_damage_player(_player: PlayerCharacter) -> bool:
	return phase == Phase.STRIKE


func on_parried(_player: PlayerCharacter, _parry_direction: Vector2) -> bool:
	if phase == Phase.STRIKE:
		_enter_phase(Phase.RECOVER)
	return true


func reset_state() -> void:
	global_position = _origin
	prev_global_position = _origin
	_strike_travel = 0.0
	_enter_phase(Phase.REST)


func _enter_phase(next: Phase) -> void:
	phase = next
	phase_timer = 0.0
	queue_redraw()


func _update_collision_shape() -> void:
	if _collision == null:
		return
	var circle := CircleShape2D.new()
	circle.radius = hit_radius
	_collision.shape = circle


func _draw() -> void:
	var path_start: Vector2 = _origin - global_position
	var path_end: Vector2 = path_start + _dir_norm * strike_distance
	draw_dashed_line(path_start, path_end, _PATH_COLOR, 2.0, 10.0)
	var tip_a: Vector2 = path_end - _dir_norm * 12.0 + _dir_norm.orthogonal() * 6.0
	var tip_b: Vector2 = path_end - _dir_norm * 12.0 - _dir_norm.orthogonal() * 6.0
	draw_line(path_end, tip_a, _PATH_COLOR, 2.0)
	draw_line(path_end, tip_b, _PATH_COLOR, 2.0)

	var tint: Color = Color.WHITE
	var pull: float = 0.0
	match phase:
		Phase.TELEGRAPH:
			var pulse: float = 0.6 + 0.4 * absf(sin(phase_timer * 12.0))
			tint = Color.WHITE.lerp(_BODY_COLOR_TELEGRAPH / _PLATE_COLOR, pulse)
			pull = _WINDUP_PULL * clampf(phase_timer / telegraph_duration, 0.0, 1.0)
			if GameSettings.attack_warning_rings:
				var ring_radius: float = lerpf(_BODY_SIZE * 0.7, hit_radius * 2.4,
						clampf(phase_timer / telegraph_duration, 0.0, 1.0))
				draw_arc(Vector2.ZERO, ring_radius, 0.0, TAU, 32, Color(_BODY_COLOR_TELEGRAPH, 0.8), 3.0)
		Phase.STRIKE:
			tint = _BODY_COLOR_STRIKE / _PLATE_COLOR
		Phase.RECOVER:
			tint = _BODY_COLOR_RECOVER / _PLATE_COLOR

	tint.a = 1.0
	var mirror: float = -1.0 if _dir_norm.x < 0.0 else 1.0
	if _dir_norm.y < -0.5:
		# Launched straight up: only the ram flies, its cradle stays on the floor
		_draw_ram(Vector2.ZERO, mirror, tint)
		draw_texture(_CRADLE, path_start - Vector2(28.0, 0.0))
	else:
		draw_set_transform(Vector2(-_CART_SETBACK * mirror, 0.0), 0.0, Vector2(mirror, 1.0))
		draw_texture(_CART, Vector2(-42.0, 0.0), tint)
		_draw_ram(-_dir_norm * (_CART_SETBACK + pull), mirror, tint)


func _draw_ram(at: Vector2, mirror: float, tint: Color) -> void:
	draw_set_transform(at, _dir_norm.angle(), Vector2(1.0, mirror))
	draw_texture(_RAM, Vector2(-56.0, -28.0), tint)
	draw_set_transform(Vector2.ZERO)
