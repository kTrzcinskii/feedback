class_name LevelTransitionService
extends Node

var _pending_start_id: StringName = &""
var _pending_player_hp: int = -1
var _transition_pending: bool = false
var _pending_player: PlayerCharacter = null


func transition_to(destination: PackedScene, start_id: StringName, player: PlayerCharacter) -> Error:
	if _transition_pending:
		push_error("A room transition is already in progress.")
		return ERR_BUSY
	if destination == null or str(start_id).is_empty() or not is_instance_valid(player):
		push_error("Room transition requires a destination scene, start ID, and valid player.")
		return ERR_INVALID_PARAMETER

	_pending_start_id = start_id
	_pending_player_hp = player.hp
	_pending_player = player
	_transition_pending = true
	call_deferred("_change_scene", destination)
	return OK


func _change_scene(destination: PackedScene) -> void:
	# The player may have been hit or killed later in the tick that touched the exit
	if is_instance_valid(_pending_player):
		if _pending_player.is_dead:
			_clear_pending_transition()
			return
		_pending_player_hp = _pending_player.hp
	_pending_player = null
	var result: Error = get_tree().change_scene_to_packed(destination)
	if result != OK:
		_clear_pending_transition()
		push_error("Could not change to destination room (error %d)." % result)
		return
	# The destination normally consumes this in _ready; clear it anyway so a non-TestLevel room can't wedge it
	await get_tree().scene_changed
	_clear_pending_transition()


func consume_pending_transition() -> Dictionary:
	if not _transition_pending:
		return {}
	var transition := {
		"start_id": _pending_start_id,
		"player_hp": _pending_player_hp,
	}
	_clear_pending_transition()
	return transition


func _clear_pending_transition() -> void:
	_pending_start_id = &""
	_pending_player_hp = -1
	_pending_player = null
	_transition_pending = false
