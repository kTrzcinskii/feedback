## The room builds its interface from hud.tscn and it tracks the player it is given.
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
	var column := hud.get_node("Layout/Margin/TopLeft") as Control
	var subtitle := hud.get_node("%Subtitle") as Label
	_check(column.get_node("Title") is Label and column.get_node_or_null("Health") is HBoxContainer,
			"hud: the corner column comes from the scene")
	_check(subtitle.text == room.room_subtitle, "hud: shows the room subtitle")
	_check(hud._hp_pips.size() == room.player.max_hp, "hud: one pip per HP")
	var inventory := hud.get_node("%InventoryRow") as Control
	var health := hud.get_node("%Health") as Control
	_check(inventory.get_parent() == health.get_parent()
			and absf(inventory.global_position.x - health.global_position.x) < 0.5
			and inventory.global_position.y >= health.get_global_rect().end.y,
			"hud: the inventory row sits in the corner column under the health")
	_check((inventory.get_node("ConsumableSlots") as HBoxContainer).get_child_count()
			== room.player.consumable_slots.size(), "hud: one slot per consumable")
	_check(room.find_child("ShopUI", true, false) != null, "hud: hosts the shop")
	_check(column.global_position.distance_to(MARGIN) < 0.5,
			"hud: the corner column sits at the screen margin (%s)" % column.global_position)

	var telemetry := hud.get_node("%Telemetry") as Label
	var view := root.get_visible_rect().size
	_check(absf(telemetry.get_global_rect().end.x - (view.x - MARGIN.x)) < 0.5,
			"hud: the telemetry hugs the right margin")
	_check(telemetry.get_global_rect().position.y >= MARGIN.y, "hud: the telemetry sits below the top margin")

	var pips := hud._hp_pips
	var full := hud._HUD_THEME.get_color(&"full", &"HealthPips")
	var pip := pips[0] as HealthPip
	pip.color = Color.RED
	_check(pip.color == Color.RED and pip.custom_minimum_size.x >= 16,
			"hud: a pip is a tintable HealthPip")
	_check(_all_full(pips, full, 0), "hud: the other pips stay full")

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
