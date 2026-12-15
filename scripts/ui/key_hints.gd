class_name KeyHints
extends RefCounted

## Key names for input actions, read from the InputMap so UI hints and the
## controls screen never drift from project.godot.


## Every keyboard key bound to the action, in binding order.
static func key_names(action: StringName) -> PackedStringArray:
	var names := PackedStringArray()
	if not InputMap.has_action(action):
		return names
	for binding in InputMap.action_get_events(action):
		if binding is InputEventKey:
			names.append(_key_name(binding as InputEventKey))
	return names


## First keyboard key bound to the action, or an empty string when it has none.
static func key_hint(action: StringName) -> String:
	var names := key_names(action)
	return names[0] if not names.is_empty() else ""


static func _key_name(binding: InputEventKey) -> String:
	if binding.keycode != KEY_NONE:
		return binding.as_text_keycode()
	if binding.physical_keycode != KEY_NONE:
		return binding.as_text_physical_keycode()
	return binding.as_text_key_label()
