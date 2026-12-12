extends Control

const Item := PlayerCharacter.Item

var player: PlayerCharacter
var _pending := Item.EMPTY
@onready var overlay: ColorRect = $Overlay
@onready var offer: Label = $Overlay/Panel/Offer


func _near_merchant() -> bool:
	for merchant: Area2D in get_tree().get_nodes_in_group("merchants"):
		if merchant.overlaps_body(player):
			return true
	return false


func _physics_process(_delta: float) -> void:
	var status := _balance()
	if player.item_count:
		status += "    [Q] %s ×%d" % [_item_name(player.held_item), player.item_count]
	if not player.is_dead and _near_merchant():
		status += "\n[F] Trade"
	$Status.text = status


func _balance() -> String:
	return "1 credit" if player.credits == 1 else "%d credits" % player.credits


func _item_name(item: Item) -> String:
	return "Tonic" if item == Item.TONIC else "Shield"


func _unhandled_key_input(event: InputEvent) -> void:
	if not event.is_pressed() or event.is_echo():
		return
	if overlay.visible:
		_trade(event.keycode)
	elif get_tree().paused or player.is_dead:
		return
	elif event.keycode == KEY_F and _near_merchant():
		get_tree().paused = true
		overlay.show()
		_show_stock()
	elif event.keycode == KEY_Q:
		player.use_item()
	else:
		return
	get_viewport().set_input_as_handled()


func _show_stock() -> void:
	_pending = Item.EMPTY
	offer.text = "%s     ·     1 credit each\n\n[1]  Tonic     +1 HP\n[2]  Shield     2s invulnerability\n\n[Esc]  Leave" % _balance()


func _trade(key: Key) -> void:
	if key == KEY_ESCAPE:
		if _pending != Item.EMPTY:
			_show_stock()
		else:
			_close()
		return
	if _pending != Item.EMPTY:
		if key == KEY_ENTER and player.buy_item(_pending, true):
			_close()
		return
	if key != KEY_1 and key != KEY_2:
		return
	var item := Item.TONIC if key == KEY_1 else Item.SHIELD
	if player.buy_item(item):
		_close()
	elif player.credits <= 0:
		offer.text = "No credits left\n\n[Esc]  Leave"
	elif player.held_item == item:
		_show_stock()
		offer.text = "Stack full\n" + offer.text
	else:
		_pending = item
		offer.text = "Discard %s ×%d and buy %s ×1?\n\n[Enter]  Replace     [Esc]  Back" % [
			_item_name(player.held_item), player.item_count, _item_name(item)]


func _close() -> void:
	overlay.hide()
	get_tree().paused = false


func _exit_tree() -> void:
	if overlay.visible:
		_close()
