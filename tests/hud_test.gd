## The room builds its interface from hud.tscn: a status panel that tracks the player and a room title card.
## Run: godot --headless --path . -s res://tests/hud_test.gd
extends SceneTree

const ROOM := preload("res://scenes/levels/progression_room_01.tscn")
const MARGIN := Vector2(28, 22)

var failures: int = 0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var room := ROOM.instantiate() as TestLevel
	root.add_child(room)
	await _frames(3)
	var hud := room.hud
	_check(hud is GameHUD, "hud: the room builds a GameHUD")
	if hud == null:
		_finish()
		return
	_check(hud.player == room.player, "hud: tracks the room's player")
	var panel := hud.get_node("Layout/Margin/StatusPanel") as Control
	var title_card := hud.get_node("%TitleCard") as Control
	var room_title := hud.get_node("%RoomTitle") as Label
	_check(panel.get_node("Status/Health") is HBoxContainer, "hud: the status panel comes from the scene")
	_check(hud.find_child("Title", true, false) == null, "hud: the game title is gone from the in-game HUD")
	_check(title_card.visible and room_title.text == room.room_subtitle, "hud: names the room on the title card")
	_check(absf(title_card.get_global_rect().get_center().x - root.get_visible_rect().size.x / 2) < 1.0,
			"hud: the title card is centred")
	_check(hud._hp_pips.size() == room.player.max_hp, "hud: one pip per HP")
	_check(hud.get_node("Layout").get_node_or_null("Controls") == null,
			"hud: no key-bindings hint on screen; the pause menu lists them")
	var inventory := hud.get_node("%InventoryRow") as Control
	var health := hud.get_node("%Health") as Control
	_check(inventory.get_parent() == health.get_parent()
			and absf(inventory.global_position.x - health.global_position.x) < 0.5
			and inventory.global_position.y >= health.get_global_rect().end.y,
			"hud: the inventory row sits under the health")
	_check((inventory.get_node("ConsumableSlots") as HBoxContainer).get_child_count()
			== room.player.consumable_slots.size(), "hud: one slot per consumable")
	_check(room.find_child("ShopUI", true, false) != null, "hud: hosts the shop")
	_check(panel.global_position.distance_to(MARGIN) < 0.5,
			"hud: the status panel sits at the screen margin (%s)" % panel.global_position)

	var pips := hud._hp_pips
	var full := hud._HUD_THEME.get_color(&"full", &"HealthPips")
	var pip := pips[0] as HealthPip
	pip.color = Color.RED
	_check(pip.color == Color.RED and pip.custom_minimum_size.x >= 16, "hud: a pip is a tintable HealthPip")
	_check(_all_full(pips, full, 0), "hud: the other pips stay full")

	room.player.hp = 1
	var timer := create_timer(1.4)
	var lowest := 1.0
	var highest := 0.0
	while timer.time_left > 0.0:
		await process_frame
		lowest = minf(lowest, pips[0].modulate.a)
		highest = maxf(highest, pips[0].modulate.a)
	_check(highest > 0.9 and lowest < 0.65,
			"hud: the last pip pulses at one HP (%.2f to %.2f)" % [lowest, highest])
	_check(pips[1].modulate.a == 1.0, "hud: the other pips keep still")
	room.player.hp = room.player.max_hp
	await _frames(1)
	_check(is_equal_approx(pips[0].modulate.a, 1.0), "hud: the pulse stops when HP returns")

	var balance := hud.get_node("%Balance") as Control
	room.player.credits += 1
	await _frames(2)
	_check(balance.scale.x > 1.0, "hud: the credit counter bumps when the balance changes")
	await create_timer(0.5).timeout
	_check(balance.scale == Vector2.ONE, "hud: the bump settles")

	hud.title_card_hold = 0.05
	hud._show_title_card()
	_check(title_card.visible, "hud: the title card shows on entry")
	await create_timer(1.3).timeout
	_check(not title_card.visible, "hud: the title card fades out after the hold")
	hud.room_title = ""
	hud._show_title_card()
	_check(not title_card.visible, "hud: a room without a name gets no card")

	room.player.is_dead = true
	await physics_frame
	_check(room.player.is_dead and inventory.visible
			and inventory.get_node("ConsumableSlots").visible
			and inventory.get_node("Balance").visible,
			"hud: consumable slots and credits stay visible while dying")
	room.player.is_dead = false
	room.free()
	await _frames(1)
	_finish()


func _all_full(pips: Array, full: Color, skip: int) -> bool:
	for i in pips.size():
		if i != skip and pips[i].color != full:
			return false
	return true


func _frames(count: int) -> void:
	for i in count:
		await process_frame


func _finish() -> void:
	print("hud_test: %s (%d failure(s))" % ["FAIL" if failures else "OK", failures])
	quit(1 if failures else 0)


func _check(ok: bool, description: String) -> void:
	if not ok:
		failures += 1
	print(("  ok   " if ok else "  FAIL ") + description)
