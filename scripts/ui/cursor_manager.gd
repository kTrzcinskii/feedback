extends Node

var _ui_mode := false
var _last_input_was_mouse := true
var _cursor_visible := false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_set_cursor_visible(false)


func is_cursor_visible() -> bool:
	return _cursor_visible


func set_ui_mode(enabled: bool) -> void:
	_ui_mode = enabled
	if not enabled:
		_set_cursor_visible(false)
	elif _last_input_was_mouse:
		_set_cursor_visible(true)
	else:
		_set_cursor_visible(false)


func _set_cursor_visible(visible: bool) -> void:
	_cursor_visible = visible
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE if visible else Input.MOUSE_MODE_HIDDEN


func _input(event: InputEvent) -> void:
	if event is InputEventMouse:
		_last_input_was_mouse = true
		if _ui_mode:
			_set_cursor_visible(true)
	elif event is InputEventKey and event.pressed and not event.echo:
		_last_input_was_mouse = false
		if _ui_mode:
			_set_cursor_visible(false)
