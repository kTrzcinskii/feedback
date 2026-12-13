extends SceneTree

const Item := PlayerCharacter.Item


func _initialize() -> void:
	_run.call_deferred()


func _press(code: Key) -> void:
	var key := InputEventKey.new()
	key.pressed = true
	key.keycode = code
	root.push_input(key)
	key.pressed = false
	root.push_input(key)


func _click(button: Control) -> void:
	await process_frame
	await process_frame
	var click := InputEventMouseButton.new()
	click.position = button.get_global_rect().get_center()
	click.button_index = MOUSE_BUTTON_LEFT
	click.pressed = true
	root.push_input(click, true)
	click.pressed = false
	root.push_input(click, true)


func _run() -> void:
	for scene in ["progression_room_01", "the_proving_hall"]:
		var room := load("res://scenes/levels/%s.tscn" % scene).instantiate() as TestLevel
		root.add_child(room)
		var player := room.player
		var ui := room.find_child("ShopUI", true, false)
		var overlay := ui.get_node("Overlay") as Control
		var merchant := room.get_node("Merchant") as Merchant
		var tonic := ui.get_node("%Tonic") as Button
		var shield := ui.get_node("%Shield") as Button
		await physics_frame
		_press(KEY_F)
		_press(KEY_1)
		assert(not paused and player.item_count == 0)
		player.global_position = room.get_node("Merchant").global_position
		for i in 3:
			await physics_frame
		assert(not paused)
		var dialogue := ui.get_node("%Dialogue") as RichTextLabel
		var open_shop := ui.get_node("%OpenShop") as Button
		var prompt := ui.get_node("Trade") as Button
		assert(prompt.visible and not dialogue.is_visible_in_tree())
		if not merchant.dialogue.is_empty():
			assert(prompt.text == "Talk")
			var greeting := merchant.dialogue
			var long_entry := "On the road.\n".repeat(12)
			merchant.dialogue = ["Hello.", long_entry, "I stopped in the nearby village."]
			_press(KEY_F)
			assert(paused and dialogue.is_visible_in_tree() and not tonic.is_visible_in_tree())
			assert(dialogue.text == "Hello." and not open_shop.is_visible_in_tree())
			assert(ui.get_node("%Portrait").texture == merchant.get_node("Traveller").texture)
			_press(KEY_SPACE)
			assert(dialogue.text == long_entry and not open_shop.is_visible_in_tree())
			await _click(overlay)
			assert(dialogue.text == long_entry and dialogue.get_v_scroll_bar().value > 0)
			var scroll := dialogue.get_v_scroll_bar()
			scroll.value = scroll.max_value
			await _click(overlay)
			assert(dialogue.text == merchant.dialogue[2] and open_shop.is_visible_in_tree())
			_press(KEY_ESCAPE)
			_press(KEY_F)
			assert(dialogue.text == "Hello." and not open_shop.is_visible_in_tree())
			_press(KEY_ESCAPE)
			merchant.dialogue = greeting
			assert(not paused and prompt.text == "Talk")
		await _click(ui.get_node("Trade"))
		assert(paused and overlay.visible)
		assert(overlay.size == root.get_visible_rect().size)
		if not merchant.dialogue.is_empty():
			for line_index in merchant.dialogue.size():
				assert(dialogue.text == merchant.dialogue[line_index] and dialogue.is_visible_in_tree())
				if line_index < merchant.dialogue.size() - 1:
					_press(KEY_ENTER)
			assert(open_shop.is_visible_in_tree())
			await _click(open_shop)
		assert(not dialogue.is_visible_in_tree())
		assert(tonic.has_focus() and tonic.icon and shield.icon)
		var pos := player.position
		await physics_frame
		assert(player.position == pos)
		_press(KEY_TAB)
		assert(shield.has_focus())
		_press(KEY_UP)
		assert(ui.get_node("%Leave").has_focus())
		_press(KEY_DOWN)
		assert(shield.has_focus())
		_press(KEY_LEFT)
		assert(tonic.has_focus())
		_press(KEY_RIGHT)
		assert(shield.has_focus())
		var buy := ui.get_node("%Buy") as Button
		_press(KEY_ENTER)
		assert(not ui.get_node("%Leave").is_visible_in_tree())
		assert(buy.has_focus() and player.item_count == 0 and player.credits == 4)
		_press(KEY_ESCAPE)
		assert(shield.has_focus() and merchant.shields == 1)
		_press(KEY_ESCAPE)
		assert(not paused and player.credits == 4)

		await _click(ui.get_node("Trade"))
		assert(not dialogue.is_visible_in_tree(), "Skip greeting while still nearby")
		for i in 3:
			await _click(tonic)
			assert(paused and player.item_count == i and buy.has_focus())
			if i == 0:
				await _click(ui.get_node("%Cancel"))
				assert(tonic.has_focus() and player.credits == 4)
				await _click(tonic)
				_press(KEY_ENTER)
			else:
				await _click(buy)
			assert(paused and player.item_count == i + 1)
			assert(ui.get_node("%Leave").is_visible_in_tree() and not buy.is_visible_in_tree())
			assert(ui.get_node("%Credits").text == str(player.credits))
			assert(tonic.has_focus() if i < 2 else shield.has_focus())
		await _click(ui.get_node("%Leave"))
		await _click(ui.get_node("Held"))
		assert(player.item_count == 3, "Full HP preserves tonic")
		player.hp -= 1
		_press(KEY_SPACE)
		assert(player.item_count == 3, "Jump must not activate a focused HUD button")
		player.hp += 1
		_press(KEY_F)
		assert(tonic.disabled and shield.has_focus())
		_press(KEY_ENTER)
		assert(ui.get_node("%Cancel").has_focus() and ui.get_node("%Notice").is_visible_in_tree())
		assert("Tonic ×3" in buy.accessibility_description)
		_press(KEY_ESCAPE)
		assert(paused and player.item_count == 3 and player.credits == 1)
		await _click(shield)
		await _click(buy)
		assert(not paused and player.held_item == Item.SHIELD and player.item_count == 1)
		assert(not merchant.monitoring and player.credits == 0)
		_press(KEY_F)
		assert(not paused)
		await _click(ui.get_node("Held"))
		player.take_damage(1)
		assert(player.hp == player.max_hp and player.held_item == Item.EMPTY)
		assert(is_equal_approx(player.invulnerability_timer, 2.0))
		for tick in 2 * Engine.physics_ticks_per_second + 5:
			await physics_frame
		assert(not player.is_invulnerable() and not merchant.visible)
		player.max_stack_size = 1
		room.reset_room()
		assert(merchant.visible and merchant.tonics == 3 and merchant.shields == 1)
		assert(player.credits == 4 and player.buy_item(Item.TONIC))
		assert(not player.buy_item(Item.TONIC) and player.credits == 3)
		player.global_position = room.get_node("Merchant").global_position
		for i in 3:
			await physics_frame
		_press(KEY_F)
		if not merchant.dialogue.is_empty():
			assert(dialogue.is_visible_in_tree())
			_press(KEY_SPACE)
			assert(tonic.has_focus() and not buy.is_visible_in_tree())
		_press(KEY_ENTER)
		assert(buy.disabled and ui.get_node("%Notice").text == "Stack full")
		_press(KEY_ESCAPE)
		_press(KEY_ESCAPE)
		player.hp = 1
		_press(KEY_Q)
		assert(player.hp == 2 and player.item_count == 0)
		player.credits = 0
		_press(KEY_F)
		_press(KEY_ENTER)
		assert(buy.disabled and ui.get_node("%Cancel").has_focus())
		_press(KEY_ESCAPE)
		await _click(ui.get_node("%Leave"))
		assert(not paused)
		player.credits = 3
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
