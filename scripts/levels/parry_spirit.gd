class_name ParrySpirit
extends CharacterBody2D

## Ghost of the hero that acts out one strike dummy lesson while the player watches from the left.
## It moves with the player's own movement values and really parries the dummy, then repeats.
## It fades away once the player steps up to try.

enum Demo {
	## Waits out the lunge, then runs past while the dummy recovers
	WALK_PAST,
	## Parries the lunge
	PARRY,
	## Parries the lunge, then jumps to ride the launch
	PARRY_JUMP,
	## Jumps right as the lunge starts and parries it from above
	JUMP_PARRY,
}
enum State { WAITING, ACTING, LEAVING }

@export var demo: Demo = Demo.PARRY
@export var dummy: StrikeDummy
## The player watches from this far to the left...
@export var watch_distance: float = 700.0
## ...and takes over once closer than this.
@export var yield_distance: float = 90.0
@export var walk_distance: float = 440.0

## Above 1 to lift the hero's dark armour into a pale glow
const _TINT := Color(1.5, 2.3, 2.6)
const _ALPHA: float = 0.75
const _FADE_SPEED: float = 2.5
const _PARRY_REACH: float = 88.0
const _JUMP_AFTER_PARRY: float = 0.05
const _LINGER: float = 0.9
const _KEY_TIME: float = 0.7

var state: State = State.WAITING
var parry_count: int = 0

var _start: Vector2
var _parried: bool = false
var _parry_time: float = 0.0
var _rest_time: float = 0.0
var _key_time: float = 0.0
var _player: PlayerCharacter = null

@onready var _visual: Node2D = $PlayerVisual
@onready var _animation: PlayerAnimationTree = $PlayerVisual/AnimationTree
@onready var _burst: AnimatedSprite2D = $Burst
@onready var _keycap: PanelContainer = $Keycap
@onready var _key_label: Label = $Keycap/Key


func _ready() -> void:
	add_to_group("resettable")
	_start = global_position
	_animation.active = true
	_burst.animation_finished.connect(_burst.hide)
	_visual.modulate = _TINT
	reset_state()


func reset_state() -> void:
	state = State.WAITING
	global_position = _start
	velocity = Vector2.ZERO
	modulate.a = 0.0
	_parried = false
	_rest_time = 0.0
	_burst.hide()
	_keycap.hide()
	_face(dummy.global_position.x - _start.x)


func _physics_process(delta: float) -> void:
	if _player == null:
		_player = get_tree().get_first_node_in_group("player") as PlayerCharacter
		if _player == null:
			return

	var watched: bool = _is_watched()
	if state == State.ACTING and not watched:
		state = State.LEAVING
	var shown: bool = watched and state != State.LEAVING
	modulate.a = move_toward(modulate.a, _ALPHA if shown else 0.0, _FADE_SPEED * delta)
	if state == State.LEAVING and modulate.a <= 0.0:
		reset_state()
	if state == State.WAITING and modulate.a >= _ALPHA and _is_cue():
		state = State.ACTING
		if demo == Demo.JUMP_PARRY:
			_jump()

	if state == State.ACTING:
		_act(delta)
	_move(delta)
	_animate()
	_key_time -= delta
	_keycap.visible = _key_time > 0.0


func _is_watched() -> bool:
	var distance: float = _start.x - _player.global_position.x
	return not _player.is_dead and distance > yield_distance and distance < watch_distance


func _is_cue() -> bool:
	match demo:
		Demo.WALK_PAST:
			return dummy.phase == StrikeDummy.Phase.RECOVER and dummy.phase_timer < 0.1
		Demo.JUMP_PARRY:
			return dummy.phase == StrikeDummy.Phase.STRIKE and dummy.phase_timer < 0.05
		_:
			return _in_parry_reach()


func _in_parry_reach() -> bool:
	var offset: Vector2 = dummy.global_position - (global_position + _player.parry_origin_offset)
	# From above, wait until the dummy is underneath
	if demo == Demo.JUMP_PARRY and absf(offset.x) > 30.0:
		return false
	return dummy.is_attack_active() and offset.length() <= _PARRY_REACH


func _act(delta: float) -> void:
	if demo != Demo.WALK_PAST:
		if not _parried and _in_parry_reach():
			_parry()
		elif _parried and _parry_time >= 0.0:
			_parry_time += delta
			if demo == Demo.PARRY_JUMP and _parry_time >= _JUMP_AFTER_PARRY:
				_parry_time = -1.0
				_jump()

	if is_on_floor() and absf(velocity.x) < 5.0 and velocity.y >= 0.0:
		_rest_time += delta
		if _rest_time >= _LINGER:
			state = State.LEAVING


func _parry() -> void:
	_parried = true
	_parry_time = 0.0
	parry_count += 1
	var impulse_ch: float = dummy.impulse_override_ch if dummy.impulse_override_ch > 0.0 \
			else _player.physical_attack_impulse_ch
	var launch_dir: Vector2 = dummy.get_impulse_direction()
	velocity = velocity.slide(launch_dir) + launch_dir * impulse_ch * _player.character_height
	# The dummy's parry hook ignores who parried
	dummy.on_parried(null, -launch_dir)
	_animation.fire_parry()
	_burst.global_position = dummy.global_position
	_burst.show()
	_burst.play()
	var key: String = KeyHints.key_hint(&"Parry")
	_show_key("%s + %s" % [KeyHints.key_hint(&"ParryDown"), key] if launch_dir.y < -0.5 else key)


func _jump() -> void:
	velocity.y = -_player.jump_velocity_ch * _player.character_height
	_show_key(KeyHints.key_hint(&"Jump"))


## The same rules as the player: instant ground speed, gravity, and drag on a grounded launch.
func _move(delta: float) -> void:
	var ch: float = _player.character_height
	var was_airborne: bool = not is_on_floor()
	var running: bool = state == State.ACTING and (
			(demo == Demo.WALK_PAST and global_position.x < _start.x + walk_distance)
			or (demo == Demo.JUMP_PARRY and _rest_time <= 0.0))
	if running:
		velocity.x = _player.ground_movement_speed_ch * ch
		_face(1.0)
	elif is_on_floor():
		velocity.x = move_toward(velocity.x, 0.0, _player.ground_momentum_drag_ch * ch * delta) if _parried else 0.0
	velocity.y += _player.gravity_ch * ch * delta
	move_and_slide()
	if was_airborne and is_on_floor():
		velocity.x = 0.0


func _animate() -> void:
	if not is_on_floor():
		_animation.set_motion(PlayerAnimationTree.Motion.RISE if velocity.y < 0.0 else PlayerAnimationTree.Motion.FALL)
	elif absf(velocity.x) > 5.0:
		_animation.set_motion(PlayerAnimationTree.Motion.RUN)
	else:
		_animation.set_motion(PlayerAnimationTree.Motion.IDLE)


func _face(direction: float) -> void:
	_visual.scale.x = absf(_visual.scale.x) * (-1.0 if direction < 0.0 else 1.0)


func _show_key(text: String) -> void:
	_key_label.text = text
	_key_time = _KEY_TIME
	_keycap.reset_size()
	_keycap.position.x = -_keycap.size.x * 0.5
