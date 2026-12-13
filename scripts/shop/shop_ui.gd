extends Control

const Item := PlayerCharacter.Item
const DIALOGUE_ADVANCE_ACTION := &"ui_accept"

var player: PlayerCharacter
var _merchant: Merchant
var _greeted := false
var _dialogue_index := 0
var _pending := Item.EMPTY
var _dimmer_tween: Tween
var _view_tween: Tween
var _dialogue_tween: Tween
var _prompt_tween: Tween
@onready var dimmer: ColorRect = $Dimmer
@onready var overlay: Control = $Overlay
@onready var speech: PanelContainer = $Overlay/Speech
@onready var speech_top := speech.position.y
@onready var shop_panel: PanelContainer = $Overlay/Center/Panel
@onready var trade: Button = $Trade
@onready var held: Button = $Held


func _ready() -> void:
	trade.pressed.connect(_open)
	%OpenShop.pressed.connect(_show_stock)
	held.pressed.connect(player.use_item)
	%Tonic.pressed.connect(_select.bind(Item.TONIC))
	%Shield.pressed.connect(_select.bind(Item.SHIELD))
	%Buy.pressed.connect(_buy)
	%Cancel.pressed.connect(_back)
	%Leave.pressed.connect(_close)


func _near_merchant() -> Merchant:
	for merchant: Merchant in get_tree().get_nodes_in_group("merchants"):
		if merchant.monitoring and merchant.overlaps_body(player):
			return merchant
	return null


func _physics_process(_delta: float) -> void:
	_refresh_hud()


func _update_balance() -> void:
	$Balance/Amount.text = str(player.credits)
	$Balance/Amount.accessibility_name = "%d credits" % player.credits


func _refresh_hud() -> void:
	if overlay.visible:
		return
	_update_balance()
	held.visible = player.item_count > 0 and not player.is_dead and not get_tree().paused
	if held.visible:
		held.icon = _button(player.held_item).icon
		held.text = "×%d" % player.item_count
		held.accessibility_name = "Use %s" % _item_name(player.held_item)
		held.reset_size()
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
		if held.has_focus() or trade.has_focus():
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
	elif event.keycode == KEY_F:
		_open()
	elif event.keycode == KEY_Q:
		player.use_item()
	else:
		return
	get_viewport().set_input_as_handled()


func _open() -> void:
	if get_tree().paused or player.is_dead or not is_instance_valid(_merchant):
		return
	get_tree().paused = true
	trade.hide()
	held.hide()
	overlay.show()
	_fade_dimmer(1.0, 0.16)
	if _has_greeting():
		$Overlay/Center.hide()
		speech.show()
		%Portrait.texture = _merchant.get_node("Traveller").texture
		%Continue.text = _continue_hint()
		_dialogue_index = 0
		_show_dialogue_entry(false)
		speech.position.y = speech_top - 8.0
		_reveal_view(speech, 0.18)
		_view_tween.tween_property(speech, "position:y", speech_top, 0.18)
	else:
		_show_stock()


func _continue_hint() -> String:
	for binding in InputMap.action_get_events(DIALOGUE_ADVANCE_ACTION):
		if binding is InputEventKey:
			var key_text: String
			if binding.keycode != KEY_NONE:
				key_text = binding.as_text_keycode()
			elif binding.physical_keycode != KEY_NONE:
				key_text = binding.as_text_physical_keycode()
			else:
				key_text = binding.as_text_key_label()
			return tr("%s to continue") % key_text
	return tr("Click to continue")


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
	%Credits.text = $Balance/Amount.text
	%Credits.accessibility_name = $Balance/Amount.accessibility_name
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
	var effect := "Restore 1 HP" if item == Item.TONIC else "Block damage for 2 seconds"
	%Description.text = "%s   ·   %d left\n%s" % [_item_name(item), count, effect]
	var replacing := player.item_count > 0 and player.held_item != item
	var full := player.held_item == item and player.item_count >= player.max_stack_size
	%Buy.disabled = full or player.credits == 0
	%Buy.focus_mode = Control.FOCUS_NONE if %Buy.disabled else Control.FOCUS_ALL
	%Notice.visible = %Buy.disabled or replacing
	if %Buy.disabled:
		%Notice.text = "Stack full" if full else "No credits left"
	elif replacing:
		%Notice.text = "This discards %s ×%d." % [_item_name(player.held_item), player.item_count]
	%Buy.accessibility_description = %Notice.text if %Notice.visible else ""
	if replacing or %Buy.disabled:
		%Cancel.grab_focus()
	else:
		%Buy.grab_focus()
	_reveal_view(shop_panel, 0.14, 0.65)


func _buy() -> void:
	if player.buy_item(_pending, true):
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
