class_name GameHUD
extends CanvasLayer

## In-game interface: the room title card, health, inventory, the shop and the pause menu.
## Set `player` and `room_title` before adding it to the tree.

## The player chose Restart Room in the pause menu; the menu has already closed.
signal restart_requested

const _SHOP_SCENE := preload("res://scenes/shop/shop_ui.tscn")
const _HUD_THEME := preload("res://assets/ui/hud_theme.tres")
const _PAUSE_ACTION := &"Pause"
const _PIP_FLASH_DURATION: float = 0.6
const _LOW_HP_PULSE_SPEED: float = 5.0
const _LOW_HP_MIN_ALPHA: float = 0.55
const _CREDIT_BUMP_SCALE: float = 1.2
const _CREDIT_BUMP_DURATION: float = 0.2
const _TITLE_CARD_FADE_IN: float = 0.3
const _TITLE_CARD_FADE_OUT: float = 0.6
## Loaded by path, never preloaded: release exports leave the overlay's files out.
const _DEBUG_OVERLAY_SCENE := "res://scenes/ui/debug_overlay.tscn"

## Player whose health and credits the HUD shows. Rooms without a player skip those elements.
var player: PlayerCharacter
## Name of the room, shown on the title card when the player enters.
var room_title: String = ""
## Seconds the room name stays on screen before it fades.
@export var title_card_hold: float = 3.0
## Load the telemetry overlay. It still takes a debug build for it to appear.
@export var debug_overlay: bool = true

var _hp_pips: Array[HealthPip] = []
var _pip_flash_timer: float = 0.0
var _pip_flash_index: int = -1
var _pulse_time: float = 0.0
var _credits_seen: int = 0
var _credit_tween: Tween
var _shop = null
var _mouse_focus_lost := false

@onready var _health: HBoxContainer = %Health
@onready var _pause_menu: PauseMenu = %PauseMenu


func _ready() -> void:
	get_node("/root/CursorManager").set_ui_mode(false)
	_pause_menu.restart_requested.connect(restart_requested.emit)
	_show_title_card()
	if player == null:
		%StatusPanel.hide()
		return
	_credits_seen = player.credits
	_setup_health()
	var shop := _SHOP_SCENE.instantiate()
	_shop = shop
	shop.player = player
	shop.inventory_row = %InventoryRow
	shop.consumable_bar = %ConsumableSlots
	shop.balance_amount = %Amount
	%Layout.add_child(shop)
	# Above the status panel and title card, so the shop dimmer covers both.
	%Layout.move_child(shop, 2)
	player.player_damaged.connect(_on_player_damaged)
	if debug_overlay:
		_setup_debug_overlay()
	_update_pips()


func _input(event: InputEvent) -> void:
	if event is InputEventMouseMotion or (
			event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and not event.pressed
	):
		call_deferred("_clear_focus_after_mouse")
	elif _is_focus_navigation_event(event):
		var viewport := get_viewport()
		if viewport == null:
			return
		if viewport.gui_get_focus_owner() == null and _mouse_focus_lost:
			_restore_default_focus()
		else:
			_mouse_focus_lost = false


func _clear_focus_after_mouse() -> void:
	if not is_inside_tree():
		return
	var viewport := get_viewport()
	if viewport == null:
		return
	if viewport.gui_get_focus_owner() == null:
		return
	_mouse_focus_lost = true
	viewport.gui_release_focus()


func _restore_default_focus() -> void:
	_mouse_focus_lost = false
	if _pause_menu.visible:
		var controls: ControlsPanel = _pause_menu.get_node("%ControlsPanel")
		var accessibility: AccessibilityPanel = _pause_menu.get_node("%AccessibilityPanel")
		if accessibility.visible:
			accessibility.focus_default_control()
		elif not controls.visible:
			(_pause_menu.get_node("%Resume") as Button).grab_focus()
	elif _shop != null and _shop.is_open():
		_shop.focus_default_control()


func _is_focus_navigation_event(event: InputEvent) -> bool:
	return event.is_action_pressed(&"ui_up") or event.is_action_pressed(&"ui_down") \
			or event.is_action_pressed(&"ui_left") or event.is_action_pressed(&"ui_right") \
			or event.is_action_pressed(&"ui_focus_next") or event.is_action_pressed(&"ui_focus_prev")


func _unhandled_input(event: InputEvent) -> void:
	if not event.is_action_pressed(_PAUSE_ACTION):
		return
	# The pause key is also the shop's back key: while the shop is open, the key is theirs.
	if _shop != null and _shop.is_open():
		return
	if _pause_menu.visible:
		_pause_menu.close()
	else:
		_pause_menu.open()
	get_viewport().set_input_as_handled()


func _process(delta: float) -> void:
	var paused := get_tree().paused
	(%StatusPanel as Control).visible = player != null and not paused
	if paused:
		(%TitleCard as Control).hide()
	if player == null:
		return
	if _pip_flash_timer > 0.0:
		_pip_flash_timer = maxf(0.0, _pip_flash_timer - delta)
		if _pip_flash_timer <= 0.0:
			_pip_flash_index = -1
	_update_pips()
	_update_low_hp(delta)
	_update_credits()


## Stops the damage blink, e.g. when the room resets.
func clear_pip_flash() -> void:
	_pip_flash_timer = 0.0
	_pip_flash_index = -1
	_update_pips()


## At one HP the last pip breathes, so the player feels how close they are to a reset.
func _update_low_hp(delta: float) -> void:
	_pulse_time += delta
	var low: bool = player.hp == 1 and player.max_hp > 1 and not player.is_dead
	for i in range(_hp_pips.size()):
		var pip := _hp_pips[i]
		if low and i == 0:
			var wave: float = 0.5 + 0.5 * sin(_pulse_time * _LOW_HP_PULSE_SPEED)
			pip.modulate.a = lerpf(_LOW_HP_MIN_ALPHA, 1.0, wave)
		else:
			pip.modulate.a = 1.0


## The credit counter jumps when the balance changes.
func _update_credits() -> void:
	if player.credits == _credits_seen:
		return
	_credits_seen = player.credits
	var balance: Control = %Balance
	if _credit_tween:
		_credit_tween.kill()
	balance.pivot_offset = Vector2(0.0, balance.size.y / 2.0)
	balance.scale = Vector2.ONE * _CREDIT_BUMP_SCALE
	_credit_tween = create_tween()
	_credit_tween.tween_property(balance, "scale", Vector2.ONE, _CREDIT_BUMP_DURATION) \
			.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)


func _show_title_card() -> void:
	var card: Control = %TitleCard
	if room_title.is_empty():
		card.hide()
		return
	(%RoomTitle as Label).text = room_title
	card.show()
	card.modulate.a = 0.0
	var tween := create_tween()
	tween.tween_property(card, "modulate:a", 1.0, _TITLE_CARD_FADE_IN)
	tween.tween_interval(title_card_hold)
	tween.tween_property(card, "modulate:a", 0.0, _TITLE_CARD_FADE_OUT)
	tween.tween_callback(card.hide)


func _setup_health() -> void:
	_hp_pips.clear()
	var pip_size := _health.get_theme_constant(&"pip_size")
	for i in range(player.max_hp):
		var pip := HealthPip.new()
		pip.name = "HpPip%d" % (i + 1)
		pip.custom_minimum_size = Vector2(pip_size, pip_size)
		_health.add_child(pip)
		_hp_pips.append(pip)


func _setup_debug_overlay() -> void:
	# The release export excludes the overlay's files, so nothing may reference its script by type.
	if not OS.is_debug_build() or not ResourceLoader.exists(_DEBUG_OVERLAY_SCENE):
		return
	var overlay: Node = load(_DEBUG_OVERLAY_SCENE).instantiate()
	overlay.player = player
	overlay.room_title = room_title
	add_child(overlay)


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
