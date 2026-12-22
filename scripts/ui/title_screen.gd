class_name TitleScreen
extends Control

## First screen: start the game, read the controls, change accessibility options or quit.

## Room loaded by Start.
@export var start_scene: PackedScene

@onready var _controls: ControlsPanel = %ControlsPanel
@onready var _controls_button: Button = %Controls
@onready var _accessibility: AccessibilityPanel = %AccessibilityPanel

var _mouse_focus_lost := false


func _ready() -> void:
	get_node("/root/CursorManager").set_ui_mode(true)
	%Start.pressed.connect(_start)
	_controls_button.pressed.connect(_open_controls)
	%Quit.pressed.connect(_quit)
	_controls.closed.connect(_on_controls_closed)
	%Accessibility.pressed.connect(_open_accessibility)
	_accessibility.closed.connect(_on_accessibility_closed)
	%Start.grab_focus()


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
	if _accessibility.visible:
		_accessibility.focus_default_control()
	elif not _controls.visible:
		%Start.grab_focus()


func _is_focus_navigation_event(event: InputEvent) -> bool:
	return event.is_action_pressed(&"ui_up") or event.is_action_pressed(&"ui_down") \
			or event.is_action_pressed(&"ui_left") or event.is_action_pressed(&"ui_right") \
			or event.is_action_pressed(&"ui_focus_next") or event.is_action_pressed(&"ui_focus_prev")


func _start() -> void:
	if start_scene != null:
		get_tree().change_scene_to_packed(start_scene)


func _quit() -> void:
	get_tree().quit()


## The controls screen is modal: the menu hides so nothing behind it can take the focus.
func _open_controls() -> void:
	%Center.hide()
	_controls.open()


func _on_controls_closed() -> void:
	%Center.show()
	_controls_button.grab_focus()


func _open_accessibility() -> void:
	%Center.hide()
	_accessibility.open()


func _on_accessibility_closed() -> void:
	%Center.show()
	%Accessibility.grab_focus()
