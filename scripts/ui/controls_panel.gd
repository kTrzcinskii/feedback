class_name ControlsPanel
extends PanelContainer

## Read-only list of the game's bindings. The rows are built from the InputMap when the
## panel enters the tree, so they cannot drift from project.godot.

## Emitted by the Back button and by ui_cancel, after the panel hides itself.
signal closed

## Rows of [label, actions]. A row is skipped while none of its actions has a key.
const ROWS: Array = [
	["Move / aim left", [&"MoveLeft"]],
	["Move / aim right", [&"MoveRight"]],
	["Aim up", [&"ParryUp"]],
	["Aim down", [&"ParryDown"]],
	["Jump", [&"Jump"]],
	["Parry", [&"Parry"]],
	["Use consumable", [&"UseConsumable1", &"UseConsumable2", &"UseConsumable3"]],
	["Talk / trade", [&"Interact"]],
	["Pause", [&"Pause"]],
]

@onready var _rows: VBoxContainer = %Rows
@onready var _back: Button = %Back


func _ready() -> void:
	_back.pressed.connect(close)
	_rebuild_rows()


## Shows the panel without taking keyboard focus; ui_cancel still closes it.
func open() -> void:
	show()
	get_viewport().gui_release_focus()


func close() -> void:
	hide()
	closed.emit()


func _unhandled_key_input(event: InputEvent) -> void:
	if visible and event.is_action_pressed(&"ui_cancel"):
		get_viewport().set_input_as_handled()
		close()


func _rebuild_rows() -> void:
	for child in _rows.get_children():
		_rows.remove_child(child)
		child.queue_free()
	for row: Array in ROWS:
		var bound: Array[StringName] = []
		for action: StringName in row[1]:
			if not KeyHints.key_hint(action).is_empty():
				bound.append(action)
		if not bound.is_empty():
			_rows.add_child(_build_row(row[0], bound))


func _build_row(label: String, actions: Array[StringName]) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var name_label := Label.new()
	name_label.text = label
	name_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	name_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(name_label)
	var caps := HBoxContainer.new()
	caps.mouse_filter = Control.MOUSE_FILTER_IGNORE
	caps.theme_type_variation = &"CompactRow"
	caps.add_theme_constant_override(&"separation", 4)
	row.add_child(caps)
	for action in actions:
		for key in KeyHints.key_names(action):
			caps.add_child(_build_keycap(key))
	return row


func _build_keycap(key: String) -> PanelContainer:
	var cap := PanelContainer.new()
	cap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cap.theme_type_variation = &"Keycap"
	var text := Label.new()
	text.text = key
	text.mouse_filter = Control.MOUSE_FILTER_IGNORE
	text.theme_type_variation = &"KeyLabel"
	cap.add_child(text)
	return cap
