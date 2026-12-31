@tool
extends EditorInspectorPlugin

## Shows "_"-prefixed exports under an "Internal" category while the scene that
## declares them is being edited, and hides them entirely (headers included)
## when the object is part of a scene instance.
##
## Why the plugin draws its own header: the inspector creates native group and
## category headers before any plugin is asked about a property, and it only
## removes the empty ones while the user has favorited properties. So internal
## exports must not sit in @export_group/@export_category sections.

const Context := preload("internal_export_context.gd")
const Layout := preload("internal_section_layout.gd")
const SectionHeader := preload("internal_section_header.gd")

const INTERNAL_TITLE := "Internal"
const INTERNAL_TOOLTIP := "Exported variables prefixed with \"_\". They are only shown while editing " \
		+ "this scene directly and are hidden when the scene is instanced in another scene."

## Objects whose inspector pass is in progress, outermost first. Passes nest
## when a resource is edited inline inside another inspector.
var _pass_stack: Array[Object] = []
## Layout state per object taking part in the current passes.
var _layouts := {}
## The property handled last in the innermost pass.
var _last_property := ""
## Native-group warnings already printed, so inspector rebuilds don't repeat them.
var _warned := {}
## Objects whose first script category already has the Internal header.
var _category_header_created := {}
## The Internal header control currently in the Inspector.
var _internal_header: Control = null
## Internal property whose native editor is waiting to be moved.
var _pending_internal := ""
## Number of internal editors already moved after the header.
var _moved_internal_count := 0


func _can_handle(_object: Object) -> bool:
	return true


func _parse_begin(object: Object) -> void:
	_pass_stack.append(object)
	_last_property = ""
	_category_header_created.erase(object.get_instance_id())
	_internal_header = null
	_pending_internal = ""
	_moved_internal_count = 0
	var layout := _layout(object)
	var property_list := object.get_property_list()
	layout.begin(not _is_instanced(object), Layout.read_script(object, property_list))
	if layout.show_internal and _has_internal(layout):
		var header := SectionHeader.new()
		header.name = "InternalCategoryHeader"
		header.title = INTERNAL_TITLE
		header.tooltip_text = INTERNAL_TOOLTIP
		header.show_icon = true
		header.custom_minimum_size.y = _native_category_height()
		add_custom_control(header)


func _parse_category(object: Object, category: String) -> void:
	var layout := _layout(object)
	layout.set_category(category)
	if layout.show_internal and _has_internal(layout) \
			and _is_script_category(object, category) \
			and not _category_header_created.has(object.get_instance_id()):
		if _has_internal_header_in_inspector():
			_category_header_created[object.get_instance_id()] = true
			_internal_header = _get_internal_header()
			return
		var header := SectionHeader.new()
		header.name = "InternalCategoryHeader"
		header.title = INTERNAL_TITLE
		header.tooltip_text = INTERNAL_TOOLTIP
		header.show_icon = true
		header.custom_minimum_size.y = _native_category_height()
		add_custom_control(header)
		_internal_header = header
		_category_header_created[object.get_instance_id()] = true


func _parse_property(object: Object, _type: int, name: String, _hint: PropertyHint,
		_hint_string: String, _usage_flags: int, _wide: bool) -> bool:
	if _pass_stack.is_empty() or object != _pass_stack.back():
		# Asked outside our pass, e.g. another plugin building an editor through
		# EditorInspector.instantiate_property_editor(): answer, but never draw there.
		return Layout.is_internal(name, Layout.read_script(object)) and _is_instanced(object)
	var layout := _layout(object)
	if _pending_internal != "" and name != _pending_internal:
		_move_pending_internal()
	if name == _last_property:
		# The property we just handled, asked again by such a plugin: keep the layout untouched.
		return Layout.is_internal(name, layout.script_layout) and not layout.show_internal
	_last_property = name
	if layout.show_internal and Layout.is_internal(name, layout.script_layout):
		_pending_internal = name
	match layout.next(name):
		Layout.Action.HIDE:
			return true
		Layout.Action.OPEN:
			_warn_if_in_native_group(object, name, layout)
			if not _category_header_created.has(object.get_instance_id()):
				var internal_header := SectionHeader.new()
				internal_header.name = "InternalCategoryHeader"
				internal_header.title = INTERNAL_TITLE
				internal_header.tooltip_text = INTERNAL_TOOLTIP
				internal_header.show_icon = true
				add_custom_control(internal_header)
		Layout.Action.CLOSE:
			pass
	return false


func _parse_end(object: Object) -> void:
	if _pending_internal != "":
		_move_pending_internal()
	if not _pass_stack.is_empty() and _pass_stack.back() == object:
		_pass_stack.pop_back()
	else:
		_pass_stack.erase(object)
	_layouts.erase(object.get_instance_id())
	_category_header_created.erase(object.get_instance_id())
	_internal_header = null
	_pending_internal = ""
	_moved_internal_count = 0
	_last_property = ""


func _layout(object: Object) -> Layout:
	var key := object.get_instance_id()
	if not _layouts.has(key):
		_layouts[key] = Layout.new()
	return _layouts[key]


func _is_instanced(object: Object) -> bool:
	var node := object as Node
	return Context.is_instanced(node, Context.edited_scene_root(node))


func _is_script_category(object: Object, category: String) -> bool:
	var script := object.get_script() as Script
	if script == null:
		return false
	var global_name := script.get_global_name()
	var file_name := script.resource_path.get_file()
	var base_name := file_name.get_basename()
	return category == global_name or category == file_name or category == base_name


func _has_internal(layout: Layout) -> bool:
	for property_name in layout.script_layout.exported:
		if Layout.is_internal(property_name, layout.script_layout):
			return true
	return false


func _has_internal_header_in_inspector() -> bool:
	return _get_internal_header() != null


func _get_internal_header() -> Control:
	var inspector := EditorInterface.get_inspector()
	if inspector == null:
		return null
	return inspector.find_child("InternalCategoryHeader", true, false) as Control


func _native_category_height() -> float:
	var inspector := EditorInterface.get_inspector()
	if inspector == null:
		return 31.0
	var categories := inspector.find_children("*", "EditorInspectorCategory", true, false)
	if categories.is_empty():
		return 31.0
	var category := categories[0] as Control
	return category.size.y if category != null and category.size.y > 0.0 else 31.0


func _move_pending_internal() -> void:
	if _internal_header == null:
		_pending_internal = ""
		return
	var inspector := EditorInterface.get_inspector()
	if inspector == null:
		_pending_internal = ""
		return
	var property_name := _pending_internal
	_pending_internal = ""
	for node in inspector.find_children("*", "EditorProperty", true, false):
		var editor := node as EditorProperty
		if editor != null and editor.get_edited_property() == property_name:
			var parent := _internal_header.get_parent()
			if editor.get_parent() != parent:
				editor.reparent(parent)
			parent.move_child(editor, _internal_header.get_index() + 1 + _moved_internal_count)
			_moved_internal_count += 1
			return


## Native group headers survive on scene instances even when all of their
## properties are hidden, so an internal export inside one leaves an empty header there.
func _warn_if_in_native_group(object: Object, property_name: String, layout: Layout) -> void:
	if not layout.script_layout.groups.has(property_name):
		return
	var group: String = layout.script_layout.groups[property_name]
	var script := object.get_script() as Script
	var key := "%s:%s" % [script.resource_path if script != null else object.get_class(), property_name]
	if _warned.has(key):
		return
	_warned[key] = true
	var message := "Export Internal: \"%s\" is an internal (_-prefixed) export inside the native inspector " \
			+ "group \"%s\". Native group headers cannot be hidden on scene instances, so an empty header " \
			+ "remains there. Move internal exports out of @export_group/@export_category sections."
	push_warning(message % [property_name, group])
