class_name CoinReward
extends Node2D

@export var trigger_source_path: NodePath = ^".."
@export var trigger_signal: StringName = &"enemy_defeated"
@export_range(1, 999, 1) var reward_amount: int = 1
@export var spawn_offset: Vector2 = Vector2(0.0, -24.0)
@export var pickup_parent_path: NodePath = ^"../.."
@export var pickup_scene: PackedScene = preload("res://scenes/shop/coin_pickup.tscn")

var _triggered: bool = false
var _pickup: CoinPickup


func _ready() -> void:
	add_to_group("resettable")
	var source := get_node_or_null(trigger_source_path)
	if source == null:
		push_error("Coin reward trigger source '%s' was not found." % trigger_source_path)
		return
	if not source.has_signal(trigger_signal):
		push_error("Coin reward source '%s' has no signal '%s'." % [source, trigger_signal])
		return
	if not source.is_connected(trigger_signal, _on_triggered):
		var error: Error = source.connect(trigger_signal, _on_triggered)
		if error != OK:
			push_error("Could not connect coin reward to '%s' (error %d)." % [trigger_signal, error])


func reset_state() -> void:
	_triggered = false
	if is_instance_valid(_pickup):
		_pickup.hide()
		_pickup.set_deferred("monitoring", false)
		_pickup.queue_free()
	_pickup = null


func _on_triggered(_event_source: Object = null) -> void:
	if _triggered:
		return
	_triggered = true
	if _pickup != null and is_instance_valid(_pickup):
		return
	if reward_amount <= 0 or pickup_scene == null:
		_triggered = false
		push_error("Coin reward requires a positive amount and a pickup scene.")
		return

	var parent := get_node_or_null(pickup_parent_path) as Node2D
	if parent == null:
		_triggered = false
		push_error("Coin reward pickup parent '%s' is missing or is not Node2D." % pickup_parent_path)
		return

	var pickup := pickup_scene.instantiate() as CoinPickup
	if pickup == null:
		_triggered = false
		push_error("Coin reward scene must have a CoinPickup root.")
		return
	pickup.value = reward_amount
	pickup.position = parent.to_local(global_position + spawn_offset)
	parent.add_child(pickup)
	_pickup = pickup
