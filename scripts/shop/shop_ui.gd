extends Control

const Item := PlayerCharacter.Item

var player: PlayerCharacter
var _merchant: Merchant
var _pending := Item.EMPTY
@onready var overlay: ColorRect = $Overlay
@onready var trade: Button = $Trade
@onready var held: Button = $Held


func _ready() -> void:
	trade.pressed.connect(_open)
	held.pressed.connect(player.use_item)
	%Tonic.pressed.connect(_select.bind(Item.TONIC))
	%Shield.pressed.connect(_select.bind(Item.SHIELD))
	%Replace.pressed.connect(_buy)
	%Leave.pressed.connect(_back)


func _near_merchant() -> Merchant:
	for merchant: Merchant in get_tree().get_nodes_in_group("merchants"):
		if merchant.monitoring and merchant.overlaps_body(player):
			return merchant
	return null


func _physics_process(_delta: float) -> void:
	_refresh_hud()


func _refresh_hud() -> void:
	if overlay.visible:
		return
	$Balance.text = "1 credit" if player.credits == 1 else "%d credits" % player.credits
	held.visible = player.item_count > 0 and not player.is_dead and not get_tree().paused
	if held.visible:
		held.icon = _button(player.held_item).icon
		held.text = "Use %s ×%d" % [_item_name(player.held_item), player.item_count]
		held.reset_size()
	_merchant = null if player.is_dead or get_tree().paused else _near_merchant()
	trade.visible = _merchant != null
	if trade.visible:
		trade.position = _merchant.get_global_transform_with_canvas().origin - Vector2(trade.size.x / 2, 148)


func _button(item: Item) -> Button:
	return %Tonic if item == Item.TONIC else %Shield


func _item_name(item: Item) -> String:
	return "Tonic" if item == Item.TONIC else "Shield"


func _input(event: InputEvent) -> void:
	# Space jumps during gameplay, even after clicking or tabbing to a HUD button.
	if not overlay.visible and event is InputEventKey and event.keycode == KEY_SPACE:
		if held.has_focus() or trade.has_focus():
			get_viewport().gui_release_focus()


func _unhandled_key_input(event: InputEvent) -> void:
	if not event.is_pressed() or event.is_echo():
		return
	if overlay.visible:
		if event.is_action("ui_cancel"):
			_back()
		elif event.keycode == KEY_PAGEUP or event.keycode == KEY_PAGEDOWN:
			var scroll: VScrollBar = %Dialogue.get_v_scroll_bar()
			scroll.value += scroll.page if event.keycode == KEY_PAGEDOWN else -scroll.page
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
	%Credits.text = $Balance.text
	_show_stock()


func _show_stock() -> void:
	_pending = Item.EMPTY
	%Dialogue.text = _merchant.dialogue.strip_edges()
	%Dialogue.visible = not %Dialogue.text.is_empty()
	%Dialogue.scroll_to_line(0)
	%Replace.hide()
	%Leave.text = "Leave"
	_offer(Item.TONIC, _merchant.tonics, "Restore 1 HP")
	_offer(Item.SHIELD, _merchant.shields, "Block damage for 2 seconds")
	var first: Control = %Leave.find_next_valid_focus()
	if first:
		first.grab_focus()
	else:
		%Leave.grab_focus()


func _offer(item: Item, count: int, effect: String) -> void:
	var button := _button(item)
	var status := ""
	if count == 0:
		status = "Sold out"
	elif player.held_item == item and player.item_count >= player.max_stack_size:
		status = "Stack full"
	elif player.credits == 0:
		status = "No credits"
	button.disabled = not status.is_empty()
	if not button.disabled:
		status = "1 credit   ·   %d left" % count
	button.focus_mode = Control.FOCUS_NONE if button.disabled else Control.FOCUS_ALL
	button.text = "%s     ·     %s\n%s" % [_item_name(item), status, effect]
	button.show()


func _select(item: Item) -> void:
	_pending = item
	if player.item_count == 0 or player.held_item == item:
		_buy()
		return
	%Dialogue.show()
	%Dialogue.text = "Discard %s ×%d and buy one %s for 1 credit?" % [
		_item_name(player.held_item), player.item_count, _item_name(item)]
	%Tonic.hide()
	%Shield.hide()
	%Replace.icon = _button(item).icon
	%Replace.show()
	%Leave.text = "Cancel"
	%Leave.grab_focus()


func _buy() -> void:
	if player.buy_item(_pending, %Replace.visible):
		_merchant.sell(_pending)
		_pending = Item.EMPTY
		_back()


func _back() -> void:
	if _pending != Item.EMPTY:
		_show_stock()
		return
	overlay.hide()
	get_tree().paused = false
	_refresh_hud()
	if trade.visible:
		trade.grab_focus()


func _exit_tree() -> void:
	if overlay.visible:
		get_tree().paused = false
