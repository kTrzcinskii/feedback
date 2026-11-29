extends Node
## Camera shake and the screen-space impact effects for parries, damage and death.
## Registered as the "GameFeel" autoload so an effect can never outlive its scene or get stuck.

@export_group("Camera Shake")
## Trauma lost per second; the shake amplitude is trauma squared, so it eases out
@export var shake_decay: float = 2.6
## Offset at full trauma, in pixels
@export var shake_max_offset: Vector2 = Vector2(7.0, 5.0)
## Rotation at full trauma, in degrees
@export var shake_max_rotation_deg: float = 1.2
## How quickly the shake jitters
@export var shake_frequency: float = 28.0

@export_group("Parry Impact")
## Trauma added by parrying an attack (projectile or physical)
@export var attack_parry_shake: float = 0.45
## Trauma added by parrying a surface; lighter so bounce chains stay fluid
@export var surface_parry_shake: float = 0.3

@export_group("Damage")
## Real seconds the hurt tint lasts
@export var hurt_duration: float = 0.35
## Trauma added by taking non-lethal damage
@export var hurt_shake: float = 0.35
## Real seconds the death tint lasts
@export var death_duration: float = 0.6
## Trauma added by dying
@export var death_shake: float = 0.7
@export var hurt_color: Color = Color(0.9, 0.1, 0.15, 0.85)
## How far the hurt tint reaches toward the screen centre (0 = corners only)
@export_range(0.0, 1.0) var hurt_edge_reach: float = 0.45
## How far the death tint reaches toward the screen centre
@export_range(0.0, 1.0) var death_edge_reach: float = 0.8

## Drawn above the world (layer 0) and below the level HUD (layer 10).
const EFFECT_LAYER: int = 5

var _trauma: float = 0.0
var _noise: FastNoiseLite = FastNoiseLite.new()
var _shake_time: float = 0.0
var _camera: Camera2D = null
var _camera_rest_offset: Vector2 = Vector2.ZERO
var _camera_rest_rotation: float = 0.0

var _rect: ColorRect = null
var _material: ShaderMaterial = null
var _impact_age: float = INF
var _impact_duration: float = 1.0
var _tint_age: float = INF
var _tint_duration: float = 1.0
var _tint_strength: float = 0.0


func _ready() -> void:
	_noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	_noise.frequency = 0.9
	_setup_effect_layer()
	set_process(false)


func _process(delta: float) -> void:
	_shake_time += delta
	_update_shake(delta)
	_update_effect(delta)
	set_process(_trauma > 0.0 or _impact_age < _impact_duration or _tint_age < _tint_duration)


## Adds trauma (0..1); the shake amplitude is trauma squared and eases out over time.
func shake(amount: float) -> void:
	_trauma = clampf(_trauma + amount, 0.0, 1.0)
	set_process(true)


## Screen effect and shake for a successful parry. p_viewport_position is the parry point in
## viewport coordinates (world position through the canvas transform). The effect lasts exactly
## p_duration seconds: the caller passes the time until the parry is ready again, so the glow
## never outlives the cooldown.
func parry_impact(p_viewport_position: Vector2, p_duration: float, p_category: StringName = &"attack") -> void:
	_impact_age = 0.0
	_impact_duration = maxf(0.01, p_duration)
	var view_size: Vector2 = get_viewport().get_visible_rect().size
	_material.set_shader_parameter("impact_center", p_viewport_position / view_size)
	shake(surface_parry_shake if p_category == &"surface" else attack_parry_shake)
	set_process(true)


## Red tint creeping in from the screen edges, plus a light shake.
func hurt() -> void:
	_start_tint(hurt_duration, 1.0, hurt_color, hurt_edge_reach)
	shake(hurt_shake)


## Stronger red tint flooding most of the screen, plus a heavier shake.
func death() -> void:
	_start_tint(death_duration, 1.0, hurt_color, death_edge_reach)
	shake(death_shake)


## Stops every effect and settles the camera (room reset).
func clear() -> void:
	_trauma = 0.0
	_impact_age = INF
	_tint_age = INF
	_release_camera(true)
	_update_effect(0.0)
	set_process(false)


func is_effect_visible() -> bool:
	return _rect != null and _rect.visible


func get_effect_material() -> ShaderMaterial:
	return _material


func get_trauma() -> float:
	return _trauma


func _start_tint(duration: float, strength: float, color: Color, reach: float) -> void:
	_tint_age = 0.0
	_tint_duration = maxf(0.01, duration)
	_tint_strength = strength
	_material.set_shader_parameter("edge_color", color)
	_material.set_shader_parameter("edge_reach", reach)
	set_process(true)


func _update_shake(delta: float) -> void:
	_trauma = maxf(0.0, _trauma - shake_decay * delta)
	var camera: Camera2D = get_viewport().get_camera_2d()
	if camera != _camera:
		_release_camera(true)
		_camera = camera
		if camera != null:
			_camera_rest_offset = camera.offset
			_camera_rest_rotation = camera.rotation
	if _camera == null:
		return
	var amount: float = _trauma * _trauma
	var t: float = _shake_time * shake_frequency
	_camera.offset = _camera_rest_offset + Vector2(
			_noise.get_noise_2d(t, 0.0), _noise.get_noise_2d(t, 37.0)) * shake_max_offset * amount
	_camera.rotation = _camera_rest_rotation + (
			deg_to_rad(_noise.get_noise_2d(t, 91.0)) * shake_max_rotation_deg * amount)
	if _trauma <= 0.0:
		_release_camera(true)


## Puts the shaken camera back to rest. p_forget also drops it as the shake target.
func _release_camera(p_forget: bool) -> void:
	if _camera != null and is_instance_valid(_camera):
		_camera.offset = _camera_rest_offset
		_camera.rotation = _camera_rest_rotation
	if p_forget:
		_camera = null


func _update_effect(delta: float) -> void:
	_impact_age += delta
	_tint_age += delta
	var impact_live: bool = _impact_age < _impact_duration
	var tint_live: bool = _tint_age < _tint_duration
	_rect.visible = impact_live or tint_live
	if not _rect.visible:
		_material.set_shader_parameter("impact_strength", 0.0)
		_material.set_shader_parameter("edge_strength", 0.0)
		return
	if impact_live:
		var progress: float = clampf(_impact_age / _impact_duration, 0.0, 1.0)
		_material.set_shader_parameter("impact_progress", progress)
		_material.set_shader_parameter("impact_strength", 1.0)
	else:
		_material.set_shader_parameter("impact_strength", 0.0)
	if tint_live:
		var remaining: float = 1.0 - clampf(_tint_age / _tint_duration, 0.0, 1.0)
		_material.set_shader_parameter("edge_strength", _tint_strength * remaining)
	else:
		_material.set_shader_parameter("edge_strength", 0.0)


func _setup_effect_layer() -> void:
	_rect = ColorRect.new()
	_rect.name = "ImpactEffect"
	_rect.material = ShaderMaterial.new()
	_material = _rect.material as ShaderMaterial
	_material.shader = preload("res://assets/shaders/parry_impact.gdshader")
	_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_rect.visible = false

	var layer := CanvasLayer.new()
	layer.name = "GameFeelLayer"
	layer.layer = EFFECT_LAYER
	layer.add_child(_rect)
	add_child(layer)
