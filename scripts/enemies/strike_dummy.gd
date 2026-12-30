@tool
class_name StrikeDummy
extends Area2D

enum Phase { REST, TELEGRAPH, STRIKE, RECOVER }
## Where the lunge goes. Sideways dummies ride a cart; vertical ones launch from a cradle on the floor or ceiling.
enum Direction { RIGHT, LEFT, UP, DOWN }

@export_group("Strike Cycle")
@export var rest_duration: float = 1.2
@export var telegraph_duration: float = 0.8
@export var recover_duration: float = 1.0
## Lunge direction; the art turns to match it in the editor as well as at play
@export var strike_direction: Direction = Direction.RIGHT:
	set(value):
		strike_direction = value
		_update_direction()
@export var strike_distance: float = 288.0:
	set(value):
		strike_distance = value
		queue_redraw()
@export var strike_speed: float = 1440.0

@export_group("Combat")
## Impulse granted to the player on parry in CH/s; below 0 uses the player default
@export var impulse_override_ch: float = -1.0
## Radius of the hit area; the prefab's hit circle is scaled to show it in the editor
@export var hit_radius: float = 24.0:
	set(value):
		hit_radius = maxf(8.0, value)
		_update_collision_shape()
## How far the centre of the ram's face is from its pivot; the hit area is centred there
@export_range(0.0, 64.0, 1.0, "suffix:px") var face_offset: float = 24.0:
	set(value):
		face_offset = maxf(0.0, value)
		_update_visuals()

@export_group("Look")
## Mid-tone of the art; tints are divided by it so the ram shows the phase colour
@export var plate_tone: Color = Color("66707a")
@export var telegraph_color: Color = Color(1.0, 0.62, 0.28, 1.0)
@export var strike_color: Color = Color(0.95, 0.25, 0.3, 1.0)
@export var recover_color: Color = Color(0.3, 0.32, 0.38, 1.0)
@export var path_color: Color = Color(0.55, 0.62, 0.72, 0.5)
## Sits the ram back on its cart, so its face rather than its log fills the hit area
@export var cart_setback: float = 14.0
## How far the wind-up pulls the ram back along the cart
@export var windup_pull: float = 6.0
## How fast the ram returns to its origin while recovering (lerp rate per second)
@export var recover_return_speed: float = 6.0

## Warning ring radius at the start of the wind-up; it grows to hit_radius * _RING_REACH
const _RING_START_RADIUS: float = 33.6
const _RING_REACH: float = 2.4
const _PULSE_SPEED: float = 12.0

var phase: Phase = Phase.REST
var phase_timer: float = 0.0
var prev_global_position: Vector2 = Vector2.ZERO

## The art lives in res://scenes/enemies/strike_dummy.tscn; the script only moves and tints it.
## Looked up lazily (not @onready) so the setters can lay the art out before _ready: when the editor
## reloads this script it re-applies every property but never calls _ready again.
var _cart: Sprite2D = null
var _ram: Node2D = null
var _cradle: Sprite2D = null
var _collision: CollisionShape2D = null

var _origin: Vector2 = Vector2.ZERO
var _dir_norm: Vector2 = Vector2.RIGHT
var _strike_start: Vector2 = Vector2.ZERO
var _strike_travel: float = 0.0


func _ready() -> void:
	if not _fetch_art():
		push_error("StrikeDummy '%s' is missing the nodes of res://scenes/enemies/strike_dummy.tscn" % name)
		set_physics_process(false)
		return
	if Engine.is_editor_hint():
		# The editor only shows the art laid out for this dummy's strike; the cycle runs at play
		_update_direction()
		_update_collision_shape()
		set_physics_process(false)
		return
	add_to_group("parryable_attacks")
	add_to_group("resettable")
	_origin = global_position
	prev_global_position = global_position
	_strike_travel = 0.0
	_update_direction()
	_update_collision_shape()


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
			global_position = global_position.lerp(_origin, clampf(delta * recover_return_speed, 0.0, 1.0))
			if phase_timer >= recover_duration:
				global_position = _origin
				_enter_phase(Phase.REST)

	_update_visuals()
	queue_redraw()


func is_attack_active() -> bool:
	return phase == Phase.STRIKE


func get_attack_category() -> StringName:
	return &"physical"


func get_impulse_direction() -> Vector2:
	return _dir_norm


func get_hit_radius() -> float:
	return hit_radius


## Centre of the hit area relative to this node, so hits are measured from the ram's face rather than its log.
func get_hit_offset() -> Vector2:
	return _ram_offset(absf(_dir_norm.y) > 0.5, 0.0) + _dir_norm * face_offset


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
	_update_visuals()
	queue_redraw()


## The prefab's circle keeps its design-time radius; the node is scaled to the hit area instead,
## so each instance shows its own radius in the editor without touching the shared shape resource.
func _update_collision_shape() -> void:
	if not _fetch_art():
		return
	var circle := _collision.shape as CircleShape2D
	if circle == null or circle.radius <= 0.0:
		return
	_collision.scale = Vector2.ONE * (hit_radius / circle.radius)


func _update_direction() -> void:
	_dir_norm = _direction_vector(strike_direction)
	_update_visuals()
	queue_redraw()


## True once the prefab's nodes are all present. Re-reads them while any is still missing,
## since the setters run before the scene's children exist.
func _fetch_art() -> bool:
	if _ram != null and _cart != null and _cradle != null and _collision != null:
		return true
	_cart = get_node_or_null("Cart") as Sprite2D
	_ram = get_node_or_null("Ram") as Node2D
	_cradle = get_node_or_null("Cradle") as Sprite2D
	_collision = get_node_or_null("CollisionShape2D") as CollisionShape2D
	return _ram != null and _cart != null and _cradle != null and _collision != null


## Anything but a known direction lunges right.
static func _direction_vector(direction: Direction) -> Vector2:
	match direction:
		Direction.LEFT:
			return Vector2.LEFT
		Direction.UP:
			return Vector2.UP
		Direction.DOWN:
			return Vector2.DOWN
		_:
			return Vector2.RIGHT


## Moves and tints the prefab's art to match the phase.
func _update_visuals() -> void:
	if not _fetch_art():
		return
	var vertical: bool = absf(_dir_norm.y) > 0.5
	var mirror: float = -1.0 if _dir_norm.x < 0.0 else 1.0
	var tint: Color = Color.WHITE
	var pull: float = 0.0
	match phase:
		Phase.TELEGRAPH:
			var pulse: float = 0.6 + 0.4 * absf(sin(phase_timer * _PULSE_SPEED))
			tint = Color.WHITE.lerp(telegraph_color / plate_tone, pulse)
			pull = windup_pull * clampf(phase_timer / telegraph_duration, 0.0, 1.0)
		Phase.STRIKE:
			tint = strike_color / plate_tone
		Phase.RECOVER:
			tint = recover_color / plate_tone
	tint.a = 1.0

	_ram.modulate = tint
	_cart.modulate = tint
	_ram.rotation = _dir_norm.angle()
	_ram.scale = Vector2(1.0, mirror)
	_cart.visible = not vertical
	_cradle.visible = vertical
	if vertical:
		# Only the ram flies; its cradle stays put on the floor, or upside down on the ceiling.
		# The editor shows the dummy at rest, so its cradle sits at the node's own origin.
		_cradle.position = Vector2.ZERO if Engine.is_editor_hint() else _origin - global_position
		_cradle.scale = Vector2(1.0, -1.0 if _dir_norm.y > 0.0 else 1.0)
	else:
		_cart.position = Vector2(-cart_setback * mirror, 0.0)
		_cart.scale = Vector2(mirror, 1.0)
	_ram.position = _ram_offset(vertical, pull)
	# The hit circle sits on the ram's face
	_collision.position = _ram.position + _dir_norm * face_offset


## Where the ram's pivot sits relative to this node: on its cart for sideways lunges, on the spot for vertical ones.
func _ram_offset(vertical: bool, pull: float) -> Vector2:
	if vertical:
		return Vector2.ZERO
	return -_dir_norm * (cart_setback + pull)


## Only the overlays that depend on the strike are drawn; the art itself is made of sprite nodes.
func _draw() -> void:
	# In the editor the dummy sits at its origin, which the editor moves with the node
	var path_start: Vector2 = Vector2.ZERO if Engine.is_editor_hint() else _origin - global_position
	var path_end: Vector2 = path_start + _dir_norm * strike_distance
	draw_dashed_line(path_start, path_end, path_color, 2.0, 10.0)
	var tip_a: Vector2 = path_end - _dir_norm * 12.0 + _dir_norm.orthogonal() * 6.0
	var tip_b: Vector2 = path_end - _dir_norm * 12.0 - _dir_norm.orthogonal() * 6.0
	draw_line(path_end, tip_a, path_color, 2.0)
	draw_line(path_end, tip_b, path_color, 2.0)

	if phase == Phase.TELEGRAPH and GameSettings.attack_warning_rings:
		var windup: float = clampf(phase_timer / telegraph_duration, 0.0, 1.0)
		var ring_radius: float = lerpf(_RING_START_RADIUS, hit_radius * _RING_REACH, windup)
		draw_arc(Vector2.ZERO, ring_radius, 0.0, TAU, 32, Color(telegraph_color, 0.8), 3.0)
