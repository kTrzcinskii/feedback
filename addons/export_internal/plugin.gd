@tool
extends EditorPlugin

## Registers the inspector plugin behind the "_"-prefixed "internal" exports.

const INSPECTOR_PLUGIN: Script = preload("export_internal_inspector_plugin.gd")

var _inspector_plugin: EditorInspectorPlugin = null


func _enter_tree() -> void:
	_inspector_plugin = INSPECTOR_PLUGIN.new() as EditorInspectorPlugin
	add_inspector_plugin(_inspector_plugin)


func _exit_tree() -> void:
	if _inspector_plugin != null:
		remove_inspector_plugin(_inspector_plugin)
		_inspector_plugin = null
