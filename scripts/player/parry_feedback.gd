class_name ParryFeedback
extends Node2D

@export var use_voice_cues: bool = false
@export var success_voice: AudioStream
@export var failure_voice: AudioStream

@onready var _active_sector: Polygon2D = $ActiveSector
@onready var _success_burst: AnimatedSprite2D = $SuccessBurst
@onready var _success_sound: AudioStreamPlayer = $SuccessSound
@onready var _failure_sound: AudioStreamPlayer = $FailureSound
@onready var _hurt_sound: AudioStreamPlayer = $HurtSound
@onready var _death_sound: AudioStreamPlayer = $DeathSound


func _ready() -> void:
	if use_voice_cues:
		_success_sound.stream = success_voice
		_failure_sound.stream = failure_voice


## Camera shake and screen effects live in the GameFeel autoload; null if it is missing.
func _feel() -> Node:
	return get_node_or_null("/root/GameFeel")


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
	var feel := _feel()
	if feel != null:
		feel.clear()


func _on_parry_succeeded(_target: Object, category: StringName, _direction: Vector2, _velocity: Vector2) -> void:
	# TODO: spawn new success burst for each successful parry, that way
	# multiple parrys can be properly stacked
	_success_burst.stop()
	_success_burst.show()
	_success_burst.play(&"burst")
	_success_sound.play()
	# This node sits at the parry origin, so the screen effect radiates from the body.
	var feel := _feel()
	if feel != null:
		feel.parry_impact(get_viewport().get_canvas_transform() * global_position, category)


func _on_parry_failed(_projectile: ParryableProjectile) -> void:
	_failure_sound.play()


func _on_player_damaged(_source: Object, remaining_hp: int) -> void:
	if remaining_hp <= 0:
		return
	_hurt_sound.play()
	var feel := _feel()
	if feel != null:
		feel.hurt()


func _on_player_died(_source: Object) -> void:
	_death_sound.play()
	var feel := _feel()
	if feel != null:
		feel.death()
