class_name LevelTransitionService
extends Node

## When non empty transition is pending
var _pending: Dictionary = {}


func transition_to(destination: PackedScene, start_id: StringName, player: PlayerCharacter) -> Error:
	if not _pending.is_empty():
		push_error("A room transition is already in progress.")
		return ERR_BUSY
	if destination == null or str(start_id).is_empty() or not is_instance_valid(player):
		push_error("Room transition requires a destination scene, start ID, and valid player.")
		return ERR_INVALID_PARAMETER

	_pending = {
		"start_id": start_id,
		"player_hp": player.hp,
		"item": player.held_item,
		"count": player.item_count,
		"credits": player.credits,
	}
	call_deferred("_change_scene", destination)
	return OK


func _change_scene(destination: PackedScene) -> void:
	var result: Error = get_tree().change_scene_to_packed(destination)
	if result != OK:
		_pending = {}
		push_error("Could not change to destination room (error %d)." % result)


func consume_pending_transition() -> Dictionary:
	var transition := _pending
	_pending = {}
	return transition
