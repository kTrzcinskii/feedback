class_name CoinPickup
extends Area2D

@export_range(1, 999, 1) var value: int = 1

var _initial_global_position: Vector2
var _collected: bool = false
@onready var _collect_sound: AudioStreamPlayer2D = $CollectSound as AudioStreamPlayer2D


func _ready() -> void:
	add_to_group("resettable")
	add_to_group("coin_pickups")
	_initial_global_position = global_position
	body_entered.connect(_on_body_entered)


func reset_state() -> void:
	if is_queued_for_deletion():
		return
	_collected = false
	global_position = _initial_global_position
	visible = true
	set_deferred("monitoring", true)


func _on_body_entered(body: Node2D) -> void:
	if _collected or not body is PlayerCharacter:
		return
	var player := body as PlayerCharacter
	if player.is_dead:
		return
	if value <= 0:
		push_error("Coin pickup value must be positive.")
		return

	_collected = true
	set_deferred("monitoring", false)
	hide()
	player.add_credits(value)
	_collect_sound.play()
