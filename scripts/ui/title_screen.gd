class_name TitleScreen
extends Control

## First screen: start the game, read the controls or quit.

## Room loaded by Start.
@export var start_scene: PackedScene

@onready var _controls: ControlsPanel = %ControlsPanel
@onready var _controls_button: Button = %Controls


func _ready() -> void:
	%Start.pressed.connect(_start)
	_controls_button.pressed.connect(_open_controls)
	%Quit.pressed.connect(_quit)
	_controls.closed.connect(_on_controls_closed)
	%Start.grab_focus()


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
