extends SceneTree

const PLAYER_SCENE := preload("res://scenes/character.tscn")
const ENEMY_SCENE := preload("res://scenes/enemies/ranged_enemy.tscn")
const PUZZLE_ROOM_SCENE := preload("res://scenes/levels/projectile_puzzle_room.tscn")

var failures: int = 0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	await _test_enemy_reward_and_room_reset()
	await _test_door_reward()
	await _test_room_entry_reward()
	print("coin_rewards_test: %s (%d failure(s))" % ["FAIL" if failures else "OK", failures])
	quit(1 if failures else 0)


func _test_enemy_reward_and_room_reset() -> void:
	var room := _make_room()
	var player := room.player
	var enemy := ENEMY_SCENE.instantiate() as RangedEnemy
	enemy.movement_type = RangedEnemy.MovementType.STATIONARY
	enemy.gravity = 0.0
	enemy.attack_range = 0.0
	room.add_child(enemy)
	await process_frame

	enemy.take_damage(enemy.hp)
	await process_frame
	var pickup := _first_pickup(room)
	_check(pickup != null and pickup.value == 1, "enemy defeat spawns a configured coin pickup")
	if pickup == null:
		room.queue_free()
		await process_frame
		return
	var first_pickup_id := pickup.get_instance_id()
	_check(pickup.global_position.distance_to(enemy.global_position + Vector2(0.0, -24.0)) < 0.01,
			"reward pickup spawns above the source")

	room.reset_room()
	await process_frame
	_check(_pickup_count(room) == 0, "room reset removes the old enemy drop")
	_check(player.credits == PlayerCharacter.STARTING_CREDITS,
			"room reset restores the entry credit balance")

	enemy.take_damage(enemy.hp)
	await process_frame
	pickup = _first_pickup(room)
	_check(pickup != null and pickup.get_instance_id() != first_pickup_id,
			"enemy drops a fresh pickup after room restart")
	if pickup == null:
		room.queue_free()
		await process_frame
		return
	player.global_position = pickup.global_position
	for i in 3:
		await physics_frame
	_check(player.credits == PlayerCharacter.STARTING_CREDITS + 1 and not pickup.visible,
			"player collision collects the pickup and awards its value")
	_check(pickup.get_node("CollectSound").playing,
			"collecting a coin plays its sound effect")
	pickup._on_body_entered(player)
	_check(player.credits == PlayerCharacter.STARTING_CREDITS + 1,
			"collected pickup cannot award credits twice")

	room.reset_room()
	await process_frame
	_check(player.credits == PlayerCharacter.STARTING_CREDITS,
			"room reset restores the entry credit balance")
	_check(_pickup_count(room) == 0, "room reset also removes a collected pickup")
	enemy.take_damage(enemy.hp)
	await process_frame
	_check(_pickup_count(room) == 1, "enemy can drop another coin after repeated resets")
	room.queue_free()
	await process_frame


func _test_door_reward() -> void:
	var room := PUZZLE_ROOM_SCENE.instantiate() as TestLevel
	root.add_child(room)
	var door := room.get_node("Door") as EnvDoor

	var sprite := door.get_node("AnimatedSprite2D") as AnimatedSprite2D
	sprite.speed_scale = 100.0
	door.open_door()
	await sprite.animation_finished
	await process_frame
	_check(door.is_open, "door reaches its open state")
	var pickup := _first_pickup(room)
	_check(pickup != null and pickup.value == 1,
			"projectile puzzle room door spawns its configured coin reward")
	if pickup != null:
		_check(pickup.global_position.distance_to(door.global_position + Vector2(0.0, -24.0)) < 0.01,
				"door reward appears above the door")
	door.open_door()
	_check(_pickup_count(room) == 1, "opening an already open door does not duplicate rewards")
	room.queue_free()
	await process_frame


func _test_room_entry_reward() -> void:
	var room := TestLevel.new()
	var player := PLAYER_SCENE.instantiate() as PlayerCharacter
	player.name = "CharacterBody2D"
	player.position = Vector2(500.0, 0.0)
	room.add_child(player)
	var spawn := Marker2D.new()
	spawn.position = Vector2(96.0, 8.0)
	room.add_child(spawn)
	var reward := CoinReward.new()
	reward.trigger_source_path = ^"../.."
	reward.trigger_signal = &"room_entered"
	reward.pickup_parent_path = ^"../.."
	reward.reward_amount = 3
	spawn.add_child(reward)
	root.add_child(room)
	await process_frame

	var pickup := _first_pickup(room)
	_check(pickup != null and pickup.value == 3,
			"room-entry signal spawns the configured reward at the spawn marker")
	if pickup != null:
		_check(pickup.global_position.distance_to(spawn.global_position + Vector2(0.0, -24.0)) < 0.01,
				"room-entry reward uses its component position and spawn offset")
		room.reset_room()
		await process_frame
		_check(_pickup_count(room) == 1,
				"room restart re-emits room entry and creates a fresh reward")
	room.queue_free()
	await process_frame


func _make_room() -> TestLevel:
	var room := TestLevel.new()
	var player := PLAYER_SCENE.instantiate() as PlayerCharacter
	player.name = "CharacterBody2D"
	player.position = Vector2(500.0, 0.0)
	room.add_child(player)
	root.add_child(room)
	return room


func _first_pickup(parent: Node) -> CoinPickup:
	for node in parent.get_tree().get_nodes_in_group("coin_pickups"):
		if parent.is_ancestor_of(node):
			return node as CoinPickup
	return null


func _pickup_count(parent: Node) -> int:
	var count: int = 0
	for node in parent.get_tree().get_nodes_in_group("coin_pickups"):
		if parent.is_ancestor_of(node):
			count += 1
	return count


func _check(ok: bool, description: String) -> void:
	if not ok:
		failures += 1
	print(("  ok    " if ok else "  FAIL  ") + description)
