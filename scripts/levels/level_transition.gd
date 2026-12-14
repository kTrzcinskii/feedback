class_name LevelTransitionService
extends Node

## When non empty transition is pending
var _pending: Dictionary = {}


## Queues player state and other parameters for the first room
func queue_initial_room_entry(start_id: StringName, player: PlayerCharacter) -> Error:
	if not _pending.is_empty():
		push_error("A room transition is already in progress.")
		return ERR_BUSY
	if str(start_id).is_empty() or not is_instance_valid(player):
		push_error("Initial room entry requires a start ID and a valid player.")
		return ERR_INVALID_PARAMETER
	_queue_room_entry(start_id, player)
	return OK


func transition_to(destination: PackedScene, start_id: StringName, player: PlayerCharacter) -> Error:
	if not _pending.is_empty():
		push_error("A room transition is already in progress.")
		return ERR_BUSY
	if destination == null or str(start_id).is_empty() or not is_instance_valid(player):
		push_error("Room transition requires a destination scene, start ID, and valid player.")
		return ERR_INVALID_PARAMETER

	_queue_room_entry(start_id, player)
	_change_scene.call_deferred(destination)
	return OK


func _queue_room_entry(start_id: StringName, player: PlayerCharacter) -> void:
	_pending = {
		"start_id": start_id,
		"player_hp": player.hp,
		"consumable_slots": player.consumable_slots.duplicate(),
		"credits": player.credits,
	}


func _change_scene(destination: PackedScene) -> void:
	var result: Error = get_tree().change_scene_to_packed(destination)
	if result != OK:
		_pending = {}
		push_error("Could not change to destination room (error %d)." % result)
		return
	# The destination normally consumes this in _ready; clear it anyway so a non-TestLevel room can't wedge it
	await get_tree().scene_changed
	_pending = {}


func consume_pending_transition() -> Dictionary:
	var transition := _pending
	_pending = {}
	return transition
