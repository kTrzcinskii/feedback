class_name GameHUD
extends CanvasLayer

## In-game interface: room title, health, the shop and the telemetry readout.
## Set `player` and `room_title` before adding it to the tree.

const _SHOP_SCENE := preload("res://scenes/shop/shop_ui.tscn")
const _HUD_THEME := preload("res://assets/ui/hud_theme.tres")
const _PIP_FLASH_DURATION: float = 0.6

## Player whose health the HUD shows. Rooms without a player skip those elements.
var player: PlayerCharacter
## Name of the room, shown under the game title.
var room_title: String = ""

var _hp_pips: Array[HealthPip] = []
var _pip_flash_timer: float = 0.0
var _pip_flash_index: int = -1

@onready var _health: HBoxContainer = %Health
@onready var _telemetry: Label = %Telemetry


func _ready() -> void:
	(%Subtitle as Label).text = room_title
	if player == null:
		_health.visible = false
		return
	_setup_health()
	var shop := _SHOP_SCENE.instantiate()
	shop.player = player
	shop.inventory_row = %InventoryRow
	shop.consumable_bar = %ConsumableSlots
	shop.balance_amount = %Amount
	%Layout.add_child(shop)
	# Between the corner elements and the telemetry, so the shop dimmer covers the former only.
	%Layout.move_child(shop, 1)
	player.player_damaged.connect(_on_player_damaged)
	_update_pips()
	_update_telemetry()


func _process(delta: float) -> void:
	if player == null:
		return
	if _pip_flash_timer > 0.0:
		_pip_flash_timer = maxf(0.0, _pip_flash_timer - delta)
		if _pip_flash_timer <= 0.0:
			_pip_flash_index = -1
	_update_pips()
	_update_telemetry()


## Stops the damage blink, e.g. when the room resets.
func clear_pip_flash() -> void:
	_pip_flash_timer = 0.0
	_pip_flash_index = -1
	_update_pips()


func _setup_health() -> void:
	_hp_pips.clear()
	var pip_size := _health.get_theme_constant(&"pip_size")
	for i in range(player.max_hp):
		var pip := HealthPip.new()
		pip.name = "HpPip%d" % (i + 1)
		pip.custom_minimum_size = Vector2(pip_size, pip_size)
		_health.add_child(pip)
		_hp_pips.append(pip)


func _on_player_damaged(_source: Object, remaining_hp: int) -> void:
	if remaining_hp < 0 or remaining_hp >= _hp_pips.size():
		return
	_pip_flash_index = remaining_hp
	_pip_flash_timer = _PIP_FLASH_DURATION


func _update_pips() -> void:
	if _hp_pips.is_empty() or player == null:
		return
	var full_color := _HUD_THEME.get_color(&"full", &"HealthPips")
	var empty_color := _HUD_THEME.get_color(&"empty", &"HealthPips")
	for i in range(_hp_pips.size()):
		var pip := _hp_pips[i]
		if i >= player.hp and i == _pip_flash_index and _pip_flash_timer > 0.0:
			var blink: float = 0.5 + 0.5 * absf(sin(_pip_flash_timer * 30.0))
			var flash_color := _HUD_THEME.get_color(&"damage", &"HealthPips")
			flash_color.g = lerpf(flash_color.g, 1.0, blink)
			pip.color = flash_color
		elif i < player.hp:
			pip.color = full_color
		else:
			pip.color = empty_color


func _update_telemetry() -> void:
	var ch: float = maxf(1.0, player.character_height)
	var vel_ch: Vector2 = player.velocity / ch
	var state: String = "GROUNDED" if player.is_on_floor() else "AIRBORNE"
	if player.is_invulnerable():
		state = "INVULNERABLE  %.2fs" % player.invulnerability_timer
	_telemetry.text = "\n".join([
		"HP  %d / %d     •     %s" % [player.hp, player.max_hp, state],
		"VELOCITY   %.0f, %.0f px/s  /  %.1f, %.1f CH/s" % [
			player.velocity.x, player.velocity.y, vel_ch.x, vel_ch.y,
		],
		"FPS  %d     •     PHYSICS  %d Hz" % [
			Engine.get_frames_per_second(), Engine.physics_ticks_per_second,
		],
		"PARRY %s  %.2fs" % [player.get_parry_state_name(), player.parry_timer],
		"AIM %s  LOCK %s" % [
			_format_dir(player.get_aim_direction_preview()), _format_dir(player.parry_direction),
		],
		"RANGE %.1f CH  ±%.1f°" % [player.parry_hitbox_range_ch, player.parry_angular_coverage_deg],
		"CD  SUCCESS %.2fs  /  MISS %.2fs" % [player.parry_success_cooldown, player.parry_cooldown],
	])


static func _format_dir(d: Vector2) -> String:
	var n: Vector2 = d.normalized()
	return "(%.2f, %.2f)" % [n.x, n.y]
