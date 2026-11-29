class_name ParryFeedback
extends Node2D

@export var use_voice_cues: bool = false
@export var success_voice: AudioStream
@export var failure_voice: AudioStream
@export var hurt_flash_duration: float = 0.28
@export var death_flash_duration: float = 0.45

const _FLASH_RADIUS: float = 46.0

@onready var _active_sector: Polygon2D = $ActiveSector
@onready var _success_burst: AnimatedSprite2D = $SuccessBurst
@onready var _success_sound: AudioStreamPlayer = $SuccessSound
@onready var _failure_sound: AudioStreamPlayer = $FailureSound
@onready var _hurt_sound: AudioStreamPlayer = $HurtSound
@onready var _death_sound: AudioStreamPlayer = $DeathSound

var _flash_timer: float = 0.0
var _flash_total: float = 1.0
var _flash_width: float = 4.0
var _flash_color: Color = Color(1.0, 0.3, 0.35, 0.9)


func _ready() -> void:
	if use_voice_cues:
		_success_sound.stream = success_voice
		_failure_sound.stream = failure_voice


func _process(delta: float) -> void:
	if _flash_timer > 0.0:
		_flash_timer = maxf(0.0, _flash_timer - delta)
		queue_redraw()


func _draw() -> void:
	if _flash_timer <= 0.0:
		return
	var alpha: float = _flash_timer / _flash_total
	draw_arc(_get_body_center(), _FLASH_RADIUS, 0.0, TAU, 48,
			Color(_flash_color, _flash_color.a * alpha), _flash_width)


func show_active_sector(active: bool, polygon: PackedVector2Array, direction: float) -> void:
	_active_sector.polygon = polygon
	_active_sector.rotation = direction
	_active_sector.visible = active


func clear_outcomes() -> void:
	_success_burst.stop()
	_success_burst.hide()
	_success_sound.stop()
	_failure_sound.stop()
	_hurt_sound.stop()
	_death_sound.stop()
	_flash_timer = 0.0
	queue_redraw()


func _get_body_center() -> Vector2:
	var player := get_parent() as PlayerCharacter
	if player != null:
		return -player.parry_origin_offset
	return Vector2(0.0, 32.0)


func _flash(color: Color, duration: float, width: float) -> void:
	_flash_color = color
	_flash_total = maxf(0.01, duration)
	_flash_timer = _flash_total
	_flash_width = width
	queue_redraw()


func _on_parry_succeeded(_target: Object, _category: StringName, _direction: Vector2, _velocity: Vector2) -> void:
	# TODO: spawn new success burst for each successful parry, that way
	# multiple parrys can be properly stacked
	_success_burst.stop()
	_success_burst.show()
	_success_burst.play(&"burst")
	_success_sound.play()


func _on_parry_failed(_projectile: ParryableProjectile) -> void:
	_failure_sound.play()


func _on_player_damaged(_source: Object, remaining_hp: int) -> void:
	if remaining_hp <= 0:
		return
	_hurt_sound.play()
	_flash(Color(1.0, 0.3, 0.35, 0.9), hurt_flash_duration, 4.0)


func _on_player_died(_source: Object) -> void:
	_death_sound.play()
	_flash(Color(0.9, 0.12, 0.18, 0.95), death_flash_duration, 7.0)
