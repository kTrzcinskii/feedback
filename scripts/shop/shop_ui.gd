extends Control

const Item := PlayerCharacter.Item
const DIALOGUE_ADVANCE_ACTION := &"ui_accept"
const INTERACT_ACTION := &"Interact"
const CONSUMABLE_ACTIONS: Array[StringName] = [
	&"UseConsumable1", &"UseConsumable2", &"UseConsumable3",
]

var player: PlayerCharacter
var _merchant: Merchant
var _greeted := false
var _dialogue_index := 0
var _pending := Item.EMPTY
var _dimmer_tween: Tween
var _view_tween: Tween
var _dialogue_tween: Tween
var _prompt_tween: Tween
var _slot_buttons: Array[Button] = []
## Persistent HUD widgets this script drives. The HUD assigns them before adding the shop.
var inventory_row: HBoxContainer
var consumable_bar: HBoxContainer
var balance_amount: Label
@onready var dimmer: ColorRect = $Dimmer
@onready var overlay: Control = $Overlay
@onready var speech: PanelContainer = $Overlay/Speech
@onready var speech_top := speech.position.y
@onready var shop_panel: PanelContainer = $Overlay/Center/Panel
@onready var trade: Button = $Trade


func _ready() -> void:
	trade.pressed.connect(_open)
	%OpenShop.pressed.connect(_show_stock)
	for slot in CONSUMABLE_ACTIONS.size():
		var button := Button.new()
		button.name = "Slot%d" % (slot + 1)
		button.custom_minimum_size = Vector2(32, 32)
		button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		button.theme_type_variation = &"SlotButton"
		button.pressed.connect(player.use_item.bind(slot))
		consumable_bar.add_child(button)
		_slot_buttons.append(button)

		var icon := TextureRect.new()
		icon.name = "ItemIcon"
		icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
		icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		button.add_child(icon)
		icon.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
		icon.offset_left = -10
		icon.offset_top = -10
		icon.offset_right = 10
		icon.offset_bottom = 10

		var hint := Label.new()
		hint.name = "Shortcut"
		hint.mouse_filter = Control.MOUSE_FILTER_IGNORE
		hint.theme_type_variation = &"KeyLabel"
		hint.add_theme_font_size_override(&"font_size", 11)
		hint.add_theme_color_override(&"font_outline_color", Color(0.043, 0.059, 0.078, 1))
		hint.add_theme_constant_override(&"outline_size", 3)
		hint.clip_text = true
		button.add_child(hint)
		hint.anchor_right = 1.0
		hint.offset_left = 4
		hint.offset_top = 2
		hint.offset_right = -3
	%Tonic.pressed.connect(_select.bind(Item.TONIC))
	%Shield.pressed.connect(_select.bind(Item.SHIELD))
	%Buy.pressed.connect(_buy)
	%Cancel.pressed.connect(_back)
	%Leave.pressed.connect(_close)
	_refresh_consumables()


func _near_merchant() -> Merchant:
	for merchant: Merchant in get_tree().get_nodes_in_group("merchants"):
		if merchant.monitoring and merchant.overlaps_body(player):
			return merchant
	return null


## True while the dialogue or the stock panel is up and the shop owns the pause key.
func is_open() -> bool:
	return overlay.visible


func _physics_process(_delta: float) -> void:
	_refresh_hud()


func _update_balance() -> void:
	balance_amount.text = str(player.credits)
	balance_amount.accessibility_name = "%d credits" % player.credits


func _refresh_hud() -> void:
	if overlay.visible:
		return
	_update_balance()
	_refresh_consumables()
	var nearby := null if player.is_dead or get_tree().paused else _near_merchant()
	if nearby != _merchant:
		_merchant = nearby
		_greeted = false
	if _merchant == null:
		trade.hide()
		return
	trade.text = "Talk" if _has_greeting() else "Trade"
	var origin := _merchant.get_global_transform_with_canvas().origin
	trade.position = (origin - Vector2(trade.size.x / 2, 148)).round()
	if not trade.visible:
		trade.show()
		if _prompt_tween:
			_prompt_tween.kill()
		trade.pivot_offset = trade.size * Vector2(0.5, 1.0)
		trade.scale = Vector2(0.96, 0.96)
		_prompt_tween = _fade_in(trade, 0.16, 0.4)
		_prompt_tween.tween_property(trade, "scale", Vector2.ONE, 0.16)


func _refresh_consumables() -> void:
	inventory_row.visible = not player.is_dead and not get_tree().paused
	for slot in _slot_buttons.size():
		var button := _slot_buttons[slot]
		var item := player.consumable_slots[slot]
		var empty := item == Item.EMPTY
		button.disabled = empty
		button.get_node("ItemIcon").texture = null if empty else _button(item).icon
		button.get_node("Shortcut").text = KeyHints.key_hint(CONSUMABLE_ACTIONS[slot])
		var item_label := tr("Empty") if empty else _item_name(item)
		button.accessibility_name = tr("Consumable slot %d, %s") % [slot + 1, item_label]


func _has_greeting() -> bool:
	return not _greeted and _merchant.dialogue.any(
		func(line: String) -> bool: return not line.strip_edges().is_empty()
	)


func _button(item: Item) -> Button:
	return %Tonic if item == Item.TONIC else %Shield


func _item_name(item: Item) -> String:
	return "Tonic" if item == Item.TONIC else "Shield"


func _input(event: InputEvent) -> void:
	if speech.visible and event.is_pressed() and not event.is_echo():
		var click: bool = event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT
		var scroll: VScrollBar = %Dialogue.get_v_scroll_bar()
		if click:
			if scroll.visible and scroll.get_global_rect().has_point(event.position):
				return
			if %OpenShop.visible and %OpenShop.get_global_rect().has_point(event.position):
				return
		if click or event.is_action(DIALOGUE_ADVANCE_ACTION):
			get_viewport().set_input_as_handled()
			if scroll.visible and scroll.value + %Dialogue.size.y < %Dialogue.get_content_height():
				scroll.value += scroll.page
			elif _dialogue_index + 1 < _merchant.dialogue.size():
				_dialogue_index += 1
				_show_dialogue_entry()
			else:
				_show_stock()
			return
	# Space jumps during gameplay, even after clicking or tabbing to a HUD button.
	if not overlay.visible and event is InputEventKey and event.keycode == KEY_SPACE:
		var focus := get_viewport().gui_get_focus_owner()
		if focus == trade or (focus != null and consumable_bar.is_ancestor_of(focus)):
			get_viewport().gui_release_focus()


func _unhandled_key_input(event: InputEvent) -> void:
	if not event.is_pressed() or event.is_echo():
		return
	if speech.visible and event.keycode in [KEY_PAGEUP, KEY_PAGEDOWN]:
		var scroll: VScrollBar = %Dialogue.get_v_scroll_bar()
		scroll.value += scroll.page if event.keycode == KEY_PAGEDOWN else -scroll.page
	elif overlay.visible:
		if event.is_action("ui_cancel"):
			_back()
		elif event.is_action("ui_left") or event.is_action("ui_right"):
			var focus := get_viewport().gui_get_focus_owner()
			if focus:
				if event.is_action("ui_right"):
					focus.find_next_valid_focus().grab_focus()
				else:
					focus.find_prev_valid_focus().grab_focus()
	elif get_tree().paused or player.is_dead:
		return
	elif event.is_action_pressed(INTERACT_ACTION):
		_open()
	else:
		for slot in CONSUMABLE_ACTIONS.size():
			if event.is_action_pressed(CONSUMABLE_ACTIONS[slot]):
				player.use_item(slot)
				get_viewport().set_input_as_handled()
				break
		return
	get_viewport().set_input_as_handled()


func _open() -> void:
	if get_tree().paused or player.is_dead or not is_instance_valid(_merchant):
		return
	get_tree().paused = true
	trade.hide()
	inventory_row.hide()
	overlay.show()
	_fade_dimmer(1.0, 0.16)
	if _has_greeting():
		$Overlay/Center.hide()
		speech.show()
		%Portrait.texture = _merchant.get_portrait_texture()
		_show_continue_hint()
		_dialogue_index = 0
		_show_dialogue_entry(false)
		speech.position.y = speech_top - 8.0
		_reveal_view(speech, 0.18)
		_view_tween.tween_property(speech, "position:y", speech_top, 0.18)
	else:
		_show_stock()


## "[Enter] to continue", or "Click to continue" when the key has no name.
func _show_continue_hint() -> void:
	var key := KeyHints.key_hint(DIALOGUE_ADVANCE_ACTION)
	%Keycap.visible = not key.is_empty()
	%Key.text = key
	%Hint.text = tr("to continue") if not key.is_empty() else tr("Click to continue")


func _show_dialogue_entry(animate := true) -> void:
	if _dialogue_tween:
		_dialogue_tween.kill()
	%Dialogue.text = _merchant.dialogue[_dialogue_index]
	%Dialogue.scroll_to_line(0)
	%OpenShop.visible = _dialogue_index == _merchant.dialogue.size() - 1
	%Continue.visible = not %OpenShop.visible
	%Dialogue.modulate.a = 1.0
	%OpenShop.modulate.a = 1.0
	if animate:
		_dialogue_tween = _fade_in(%Dialogue, 0.14, 0.45)
		if %OpenShop.visible:
			%OpenShop.modulate.a = 0.45
			_dialogue_tween.tween_property(%OpenShop, "modulate:a", 1.0, 0.14)


func _show_stock() -> void:
	var entering: bool = not $Overlay/Center.visible or speech.visible
	var returning: bool = %Details.visible
	_greeted = true
	speech.hide()
	$Overlay/Center.show()
	_update_balance()
	%Credits.text = balance_amount.text
	%Credits.accessibility_name = balance_amount.accessibility_name
	%Tonic.disabled = _merchant.tonics == 0
	%Shield.disabled = _merchant.shields == 0
	%Leave.show()
	%Details.hide()
	%Stock.show()
	for button: Button in [%Tonic, %Shield]:
		button.focus_mode = Control.FOCUS_NONE if button.disabled else Control.FOCUS_ALL
	if _pending != Item.EMPTY and not _button(_pending).disabled:
		_button(_pending).grab_focus()
	else:
		%Leave.find_next_valid_focus().grab_focus()
	_pending = Item.EMPTY
	if entering or returning:
		_reveal_view(shop_panel, 0.16, 0.0 if entering else 0.65)


func _select(item: Item) -> void:
	_pending = item
	%Leave.hide()
	%Stock.hide()
	%Details.show()
	%Sprite.texture = _button(item).icon
	var count := _merchant.tonics if item == Item.TONIC else _merchant.shields
	var effect := "Restore %d HP" % PlayerCharacter.TONIC_STRENGTH if item == Item.TONIC else (
		"Block damage for %s seconds" % PlayerCharacter.SHIELD_INVULNERABILITY
	)
	%Description.text = "%s   ·   %d left\n%s" % [_item_name(item), count, effect]
	var full := not player.consumable_slots.has(Item.EMPTY)
	%Buy.disabled = full or player.credits == 0
	%Buy.focus_mode = Control.FOCUS_NONE if %Buy.disabled else Control.FOCUS_ALL
	%Notice.visible = %Buy.disabled
	if %Buy.disabled:
		%Notice.text = "Consumable slots full" if full else "No credits left"
	%Buy.accessibility_description = %Notice.text if %Notice.visible else ""
	if %Buy.disabled:
		%Cancel.grab_focus()
	else:
		%Buy.grab_focus()
	_reveal_view(shop_panel, 0.14, 0.65)


func _buy() -> void:
	if player.buy_item(_pending):
		_merchant.sell(_pending)
		if _merchant.tonics + _merchant.shields == 0:
			_close()
		else:
			_show_stock()


func _back() -> void:
	if _pending != Item.EMPTY:
		_show_stock()
	else:
		_close()


func _close() -> void:
	_pending = Item.EMPTY
	speech.hide()
	$Overlay/Center.hide()
	overlay.hide()
	_fade_dimmer(0.0, 0.12)
	get_tree().paused = false
	_refresh_hud()
	if trade.visible:
		trade.grab_focus()


func _fade_in(control: Control, duration: float, from_alpha: float = 0.0) -> Tween:
	control.modulate.a = from_alpha
	var tween := create_tween().set_parallel().set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tween.tween_property(control, "modulate:a", 1.0, duration)
	return tween


func _reveal_view(control: Control, duration: float, from_alpha: float = 0.0) -> void:
	if _view_tween:
		_view_tween.kill()
	_view_tween = _fade_in(control, duration, from_alpha)


func _fade_dimmer(target: float, duration: float) -> void:
	if _dimmer_tween:
		_dimmer_tween.kill()
	_dimmer_tween = create_tween()
	_dimmer_tween.tween_property(dimmer, "self_modulate:a", target, duration)


func _exit_tree() -> void:
	if overlay.visible:
		get_tree().paused = false
