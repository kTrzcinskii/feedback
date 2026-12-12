extends SceneTree


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var room := preload("res://scenes/levels/progression_room_01.tscn").instantiate() as TestLevel
	root.add_child(room)
	var player := room.player
	var key := InputEventKey.new()
	key.pressed = true
	key.keycode = KEY_1
	root.push_input(key)
	assert(player.hp == player.max_hp)
	player.hp = 1
	root.push_input(key)
	assert(player.hp == 2, "Full health should preserve the credit")
	root.push_input(key)
	assert(player.hp == 2, "Only one purchase per attempt")
	room.reset_room()
	player.hp = 1
	root.push_input(key)
	assert(player.hp == 2, "Reset restores the credit")
	room.reset_room()
	key.keycode = KEY_2
	root.push_input(key)
	player.take_damage(1)
	assert(player.hp == player.max_hp, "Shield blocks damage")
	for tick in 2 * Engine.physics_ticks_per_second + 5:
		await physics_frame
	assert(not player.is_invulnerable(), "Shield expires")
	player.hp -= 1
	key.keycode = KEY_1
	root.push_input(key)
	assert(player.hp == player.max_hp - 1, "Both items use the same credit")
	print("shop_test: OK")
	quit()
