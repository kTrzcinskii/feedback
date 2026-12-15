extends SceneTree

const Item := PlayerCharacter.Item


func _initialize() -> void:
	_run.call_deferred()


func _press(code: Key) -> void:
	var key := InputEventKey.new()
	key.pressed = true
	key.keycode = code
	key.physical_keycode = code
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
	await process_frame
	click.pressed = false
	root.push_input(click, true)


func _run() -> void:
	var room := preload("res://scenes/levels/progression_room_01.tscn").instantiate() as TestLevel
	var merchant := room.get_node("Merchant") as Merchant
	merchant.tonics = 3
	root.add_child(room)
	var player := room.player
	var ui := room.find_child("ShopUI", true, false)
	var overlay := ui.get_node("Overlay") as Control
	var tonic := ui.get_node("%Tonic") as Button
	var shield := ui.get_node("%Shield") as Button
	await physics_frame
	var prompt := ui.get_node("Trade") as Button
	assert(prompt.focus_mode == Control.FOCUS_NONE, "Merchant prompt cannot take keyboard focus")
	assert(prompt.get_theme_stylebox(&"focus") == prompt.get_theme_stylebox(&"hover"),
			"Merchant prompt keyboard focus matches hover")
	assert(tonic.get_theme_stylebox(&"focus") == tonic.get_theme_stylebox(&"hover"),
			"Merchant stock keyboard focus matches hover")
	_press(KEY_F)
	_press(KEY_1)
	assert(not paused and player.consumable_slots.count(Item.EMPTY) == 3)
	player.global_position = room.get_node("Merchant").global_position
	for i in 3:
		await physics_frame
	assert(not paused)
	var dialogue := ui.get_node("%Dialogue") as RichTextLabel
	var open_shop := ui.get_node("%OpenShop") as Button
	var speech := ui.get_node("Overlay/Speech") as Control
	assert(prompt.visible and not dialogue.is_visible_in_tree())
	if not merchant.dialogue.is_empty():
		assert(prompt.text == "Talk")
		var greeting := merchant.dialogue
		var long_entry := "On the road.\n".repeat(12)
		merchant.dialogue = ["Hello.", long_entry, "I stopped in the nearby village."]
		_press(KEY_F)
		assert(paused and dialogue.is_visible_in_tree() and not tonic.is_visible_in_tree())
		assert(not root.get_node("/root/CursorManager").is_cursor_visible(),
				"Keyboard-opened dialogue keeps the cursor hidden")
		assert(ui.get_node("%Key").text == "Enter", "Dialogue hint uses Enter")
		assert(dialogue.text == "Hello." and not open_shop.is_visible_in_tree())
		var traveller := merchant.get_node("Traveller") as AnimatedSprite2D
		assert(ui.get_node("%Portrait").texture == traveller.sprite_frames.get_frame_texture(&"idle", 0))
		_press(KEY_SPACE)
		assert(dialogue.text == "Hello.", "Space does not advance dialogue")
		await _click(overlay)
		assert(dialogue.text == long_entry and not open_shop.is_visible_in_tree(),
				"Clicking anywhere advances a dialogue without an action button")
		await process_frame
		_press(KEY_PAGEDOWN)
		assert(dialogue.text == long_entry and dialogue.get_v_scroll_bar().value > 0)
		await _click(overlay)
		assert(dialogue.text == merchant.dialogue[2] and open_shop.is_visible_in_tree(),
				"A second click advances anywhere on the dialogue screen")
		assert(not open_shop.has_focus(),
				"Mouse advancement does not focus the dialogue action button")
		await _click(speech)
		assert(dialogue.text == merchant.dialogue[2] and open_shop.is_visible_in_tree(),
				"Clicking anywhere does not activate a visible dialogue action button")
		_press(KEY_ESCAPE)
		_press(KEY_F)
		assert(dialogue.text == "Hello." and not open_shop.is_visible_in_tree())
		_press(KEY_ESCAPE)
		merchant.dialogue = greeting
		assert(not paused and prompt.text == "Talk")
	await _click(ui.get_node("Trade"))
	assert(not paused, "Mouse clicks do not activate the merchant prompt")
	_press(KEY_F)
	assert(paused and overlay.visible)
	assert(overlay.size == root.get_visible_rect().size)
	if not merchant.dialogue.is_empty():
		for line_index in merchant.dialogue.size():
			assert(dialogue.text == merchant.dialogue[line_index] and dialogue.is_visible_in_tree())
			if line_index < merchant.dialogue.size() - 1:
				_press(KEY_ENTER)
		assert(open_shop.is_visible_in_tree())
		assert(open_shop.has_focus(), "The final dialogue button receives keyboard focus")
		_press(KEY_SPACE)
		assert(dialogue.is_visible_in_tree() and open_shop.is_visible_in_tree(),
				"Space does not activate the dialogue button")
		await _click(open_shop)
		await process_frame
		assert(root.get_viewport().gui_get_focus_owner() == null,
				"Mouse activation releases keyboard focus")
		_press(KEY_RIGHT)
		assert(shield.has_focus(), "Keyboard navigation resumes after mouse use")
		_press(KEY_LEFT)
		assert(tonic.has_focus())
		_press(KEY_RIGHT)
		assert(shield.has_focus())
		var motion := InputEventMouseMotion.new()
		motion.position = tonic.get_global_rect().get_center()
		root.push_input(motion, true)
		await process_frame
		assert(root.get_node("/root/CursorManager").is_cursor_visible(),
				"Mouse movement shows the cursor in the shop")
		assert(root.get_viewport().gui_get_focus_owner() == null,
				"Mouse movement clears keyboard focus")
		_press(KEY_RIGHT)
		assert(not root.get_node("/root/CursorManager").is_cursor_visible(),
				"Keyboard navigation hides the cursor in the shop")
		assert(shield.has_focus(), "Mouse movement resets arrow focus to Tonic")
		_press(KEY_LEFT)
		assert(tonic.has_focus())
		assert(not dialogue.is_visible_in_tree(), "The Open shop button works with the mouse")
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
	assert(buy.has_focus() and player.consumable_slots.count(Item.EMPTY) == 3 and player.credits == 4)
	_press(KEY_ESCAPE)
	assert(shield.has_focus() and merchant.shields == 1)
	_press(KEY_ESCAPE)
	assert(not paused and player.credits == 4)


	var pause_menu := room.hud.get_node("%PauseMenu") as PauseMenu
	pause_menu.open()
	await physics_frame
	assert(paused and not prompt.visible)
	pause_menu.close()
	await physics_frame
	assert(not paused and prompt.visible and prompt.text == "Trade",
			"Pause/resume preserves the skipped greeting while still nearby")
	_press(KEY_F)
	assert(paused and not dialogue.is_visible_in_tree(),
			"After resuming, the merchant opens directly to trade")
	_press(KEY_ESCAPE)
	assert(not paused)

	await _click(prompt)
	assert(not paused, "Mouse clicks do not open the merchant prompt")
	_press(KEY_F)
	assert(not dialogue.is_visible_in_tree(), "Skip greeting while still nearby")
	for stock: Button in [tonic, tonic, shield]:
		if stock == shield:
			_press(KEY_RIGHT)
		_press(KEY_ENTER)
		assert(paused and buy.has_focus())
		_press(KEY_ENTER)
		assert(ui.get_node("%Credits").text == str(player.credits))
	assert(player.consumable_slots == [Item.TONIC, Item.TONIC, Item.SHIELD])
	assert(player.credits == 1 and merchant.tonics == 1 and merchant.shields == 0)
	await _click(tonic)
	await process_frame
	assert(root.get_viewport().gui_get_focus_owner() == null,
			"Mouse stock selection releases keyboard focus")
	assert(ui.get_node("%Details").visible, "Shop stock buttons work with the mouse")
	assert(buy.disabled and ui.get_node("%Notice").text == "Consumable slots full")
	player.hp -= 1
	_press(KEY_2)
	_press(KEY_3)
	assert(player.consumable_slots == [Item.TONIC, Item.TONIC, Item.SHIELD],
			"Hotkeys cannot consume items while trading")
	assert(not player.is_invulnerable())
	assert(not player.buy_item(Item.TONIC), "A full inventory rejects purchases")
	assert(player.credits == 1 and merchant.tonics == 1)
	_press(KEY_ESCAPE)
	_press(KEY_ESCAPE)

	var slots := room.hud.get_node("%InventoryRow/ConsumableSlots") as HBoxContainer
	var balance := room.hud.get_node("%InventoryRow/Balance") as HBoxContainer
	assert(balance.get_global_rect().position.x > slots.get_global_rect().end.x)
	assert(absf(balance.get_global_rect().get_center().y - slots.get_global_rect().get_center().y) <= 1.0)
	assert(balance.get_node("Amount").text == str(player.credits))
	for i in 3:
		var slot := slots.get_child(i) as Button
		assert(slot.size == Vector2(32, 32))
		assert(slot.focus_mode == Control.FOCUS_NONE, "Consumable slots cannot take keyboard focus")
		assert(slot.get_theme_stylebox(&"focus") == slot.get_theme_stylebox(&"hover"),
				"Consumable slot keyboard focus matches hover")
		assert(slot.get_node("Shortcut").text == str(i + 1))
		assert(slot.get_node("ItemIcon").texture != null)
	player.hp = player.max_hp
	_press(KEY_1)
	assert(player.consumable_slots[0] == Item.TONIC, "Full HP preserves tonic")
	await _click(slots.get_child(0))
	assert(player.consumable_slots[0] == Item.TONIC, "Mouse clicks do not use consumables")
	player.hp -= 1
	_press(KEY_SPACE)
	assert(player.consumable_slots[0] == Item.TONIC, "Jump must not activate a focused HUD button")
	_press(KEY_Q)
	assert(player.consumable_slots[0] == Item.TONIC, "Q no longer consumes items")
	_press(KEY_2)
	assert(player.hp == player.max_hp)
	assert(player.consumable_slots == [Item.TONIC, Item.EMPTY, Item.SHIELD],
			"Using a slot leaves the other hotkeys in place")
	player.hp -= 1
	await _click(slots.get_child(0))
	assert(player.hp == player.max_hp - 1 and player.consumable_slots[0] == Item.TONIC,
			"Mouse clicks do not use consumables")
	_press(KEY_1)
	assert(player.hp == player.max_hp and player.consumable_slots[0] == Item.EMPTY)
	player.invulnerability_timer = 0.5
	_press(KEY_3)
	assert(player.consumable_slots[2] == Item.SHIELD, "Active invulnerability preserves shield")
	player.invulnerability_timer = 0.0
	_press(KEY_3)
	player.take_damage(1)
	assert(player.hp == player.max_hp and player.consumable_slots.count(Item.EMPTY) == 3)
	assert(is_equal_approx(player.invulnerability_timer, PlayerCharacter.SHIELD_INVULNERABILITY))

	_press(KEY_F)
	_press(KEY_ENTER)
	_press(KEY_ENTER)
	assert(not paused and not merchant.monitoring and player.credits == 0)
	assert(player.consumable_slots == [Item.TONIC, Item.EMPTY, Item.EMPTY])
	for tick in (ceili(PlayerCharacter.SHIELD_INVULNERABILITY * Engine.physics_ticks_per_second) + 5):
		await physics_frame
	assert(not player.is_invulnerable() and not merchant.visible)

	room.reset_room()
	assert(merchant.visible and merchant.tonics == 3 and merchant.shields == 1)
	assert(player.credits == 4 and player.consumable_slots.count(Item.EMPTY) == 3)
	player.global_position = merchant.global_position
	for i in 3:
		await physics_frame
	player.credits = 0
	_press(KEY_F)
	for line in merchant.dialogue:
		_press(KEY_ENTER)
	await _click(tonic)
	assert(ui.get_node("%Details").visible, "Shop stock buttons remain mouse-usable")
	assert(buy.disabled and ui.get_node("%Notice").text == "No credits left")
	_press(KEY_ESCAPE)
	_press(KEY_ESCAPE)
	assert(not paused)
	player.credits = 1
	assert(player.buy_item(Item.SHIELD))
	player.is_dead = true
	_press(KEY_F)
	_press(KEY_1)
	assert(not paused and player.consumable_slots[0] == Item.SHIELD)
	player.is_dead = false
	_press(KEY_1)
	assert(player.is_invulnerable() and player.consumable_slots[0] == Item.EMPTY)
	_press(KEY_F)
	assert(paused)
	room.free()
	assert(not paused)
	print("shop_test: OK")
	quit()
