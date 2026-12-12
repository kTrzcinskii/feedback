extends SceneTree

const Item := PlayerCharacter.Item


func _initialize() -> void:
	_run.call_deferred()


func _press(code: Key) -> void:
	var key := InputEventKey.new()
	key.pressed = true
	key.keycode = code
	root.push_input(key)


func _run() -> void:
	for scene in ["progression_room_01", "the_proving_hall"]:
		var room := load("res://scenes/levels/%s.tscn" % scene).instantiate() as TestLevel
		root.add_child(room)
		var player := room.player
		var overlay := room.find_child("ShopUI", true, false).get_node("Overlay") as Control
		await physics_frame
		_press(KEY_F)
		_press(KEY_1)
		assert(not paused and player.item_count == 0)
		player.global_position = room.get_node("Merchant").global_position
		for i in 3:
			await physics_frame
		assert(not paused)
		_press(KEY_F)
		assert(paused and overlay.visible)
		assert(overlay.size == root.get_visible_rect().size)
		var pos := player.position
		await physics_frame
		assert(player.position == pos)
		_press(KEY_ESCAPE)
		assert(not paused and player.credits == 4)

		for i in 3:
			_press(KEY_F)
			_press(KEY_1)
			assert(not paused and player.item_count == i + 1)
		_press(KEY_Q)
		assert(player.item_count == 3, "Full HP preserves tonic")
		_press(KEY_F)
		_press(KEY_1)
		assert(paused and player.item_count == 3 and player.credits == 1)
		_press(KEY_2)
		_press(KEY_ESCAPE)
		assert(paused and player.item_count == 3 and player.credits == 1)
		_press(KEY_2)
		_press(KEY_ENTER)
		assert(not paused and player.held_item == Item.SHIELD and player.item_count == 1)
		_press(KEY_F)
		_press(KEY_1)
		_press(KEY_ENTER)
		assert(paused and player.credits == 0 and player.held_item == Item.SHIELD)
		_press(KEY_ESCAPE)
		_press(KEY_Q)
		player.take_damage(1)
		assert(player.hp == player.max_hp and player.held_item == Item.EMPTY)
		assert(is_equal_approx(player.invulnerability_timer, 2.0))
		for tick in 2 * Engine.physics_ticks_per_second + 5:
			await physics_frame
		assert(not player.is_invulnerable())
		player.max_stack_size = 1
		room.reset_room()
		assert(player.credits == 4 and player.buy_item(Item.TONIC))
		assert(not player.buy_item(Item.TONIC) and player.credits == 3)
		player.hp = 1
		_press(KEY_Q)
		assert(player.hp == 2 and player.item_count == 0)
		player.global_position = room.get_node("Merchant").global_position
		for i in 3:
			await physics_frame
		player.is_dead = true
		_press(KEY_F)
		assert(not paused)
		player.is_dead = false
		assert(player.buy_item(Item.SHIELD))
		player.invulnerability_timer = 0.5
		_press(KEY_Q)
		assert(player.item_count == 1, "Active invulnerability preserves shield")
		player.invulnerability_timer = 0.0
		_press(KEY_F)
		assert(paused)
		_press(KEY_Q)
		assert(player.item_count == 1)
		room.free()
		assert(not paused)
	print("shop_test: OK")
	quit()
