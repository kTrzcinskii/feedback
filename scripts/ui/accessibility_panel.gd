class_name AccessibilityPanel
extends PanelContainer

## Accessibility options. Changes apply at once and are saved.

## Emitted by the Back button and by ui_cancel, after the panel hides itself.
signal closed

@onready var _rings: Button = %AttackRings


func _ready() -> void:
	%Back.pressed.connect(close)
	_rings.toggled.connect(_on_rings_toggled)


func open() -> void:
	_rings.set_pressed_no_signal(GameSettings.attack_warning_rings)
	_update_text()
	show()
	focus_default_control()


func focus_default_control() -> void:
	_rings.grab_focus()


func close() -> void:
	hide()
	closed.emit()


func _unhandled_key_input(event: InputEvent) -> void:
	if visible and event.is_action_pressed(&"ui_cancel"):
		get_viewport().set_input_as_handled()
		close()


func _on_rings_toggled(on: bool) -> void:
	GameSettings.attack_warning_rings = on
	GameSettings.save_to_disk()
	_update_text()


func _update_text() -> void:
	_rings.text = "On" if _rings.button_pressed else "Off"
