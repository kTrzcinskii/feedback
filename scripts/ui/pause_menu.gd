class_name PauseMenu
extends Control

## In-game menu. Pauses the tree while it is open.

## Emitted after the menu has closed, when the player chose Restart Room.
signal restart_requested

## Loaded on demand: preloading it would tie every room to the title screen at compile time.
const _TITLE_SCREEN := "res://scenes/ui/title_screen.tscn"

@onready var _controls: ControlsPanel = %ControlsPanel
@onready var _controls_button: Button = %Controls


func _ready() -> void:
	hide()
	%Resume.pressed.connect(close)
	%Restart.pressed.connect(_on_restart_pressed)
	_controls_button.pressed.connect(_open_controls)
	%Quit.pressed.connect(_on_quit_pressed)
	_controls.closed.connect(_on_controls_closed)


func _exit_tree() -> void:
	# The room can be freed while the menu is open; never leave the tree paused behind it.
	if visible:
		get_tree().paused = false
		get_node("/root/CursorManager").set_ui_mode(false)


func open() -> void:
	show()
	get_tree().paused = true
	get_node("/root/CursorManager").set_ui_mode(true)
	%Resume.grab_focus()


func close() -> void:
	hide()
	_controls.hide()
	%Center.show()
	get_tree().paused = false
	get_node("/root/CursorManager").set_ui_mode(false)


func _on_restart_pressed() -> void:
	close()
	restart_requested.emit()


## The controls screen is modal: the menu hides so nothing behind it can take the focus.
func _open_controls() -> void:
	%Center.hide()
	_controls.open()


func _on_controls_closed() -> void:
	%Center.show()
	_controls_button.grab_focus()


func _on_quit_pressed() -> void:
	close()
	get_tree().change_scene_to_packed(load(_TITLE_SCREEN))
