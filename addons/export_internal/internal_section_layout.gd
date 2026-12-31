## Layout decisions for one object during one inspector pass: property by
## property, should the plugin hide it, open the "Internal" category before it
## or close that category again? Pure state, so it can be checked headlessly.
extends RefCounted

## What the inspector plugin does with the property that comes next.
enum Action {
	PASS, ## Let the native editor through untouched.
	HIDE, ## Suppress the editor: the object is part of a scene instance.
	OPEN, ## Draw the "Internal" category header, then let the editor through.
	CLOSE, ## Draw the header that returns to the enclosing category.
}

## Exported variables of the object's script (names) and the native inspector
## group each one sits in, as reported by [method read_script].
var script_layout := {}
## False while the object is part of a scene instance: its internal exports are
## hidden instead of shown.
var show_internal := true
## Category the current properties belong to (script or native class name).
var category := ""
## Whether the "Internal" category is open, i.e. an internal export was shown
## and nothing has ended the section yet.
var section_open := false
## Native group the open section sits in, if any.
var _section_group := ""


## Reads the object's script the way the inspector does: which variables it
## exports and which native group (@export_group / @export_subgroup) each one
## sits in, following the inspector's own rules for groups. Returns
## {exported: {name: true}, groups: {name: group}}.
##
## The usage flags the inspector hands to plugins would not do: they differ
## between @tool scripts and the placeholders the editor uses for scripts
## without @tool. And _parse_group() only announces groups that start, not
## ones that end.
static func read_script(object: Object, p_property_list: Array = []) -> Dictionary:
	var result := {"exported": {}, "groups": {}}
	var script := object.get_script() as Script
	if script == null:
		return result
	var group := ""
	var group_base := ""
	var property_list := p_property_list
	if property_list.is_empty():
		property_list = script.get_script_property_list()
	for property in property_list:
		if property.usage & PROPERTY_USAGE_CATEGORY:
			group = ""
			group_base = ""
		elif property.usage & PROPERTY_USAGE_GROUP:
			group = property.name
			group_base = property.hint_string.get_slice(",", 0)
		elif property.usage & PROPERTY_USAGE_EDITOR:
			var name := String(property.name)
			if group_base != "" and not name.begins_with(group_base) and not group_base.begins_with(name):
				group = ""  # Prefixed groups end at the first property outside the prefix.
				group_base = ""
			result.exported[property.name] = true
			if group != "":
				result.groups[property.name] = group
	return result


## Exported script variables prefixed with "_" are internal.
static func is_internal(property_name: String, p_script_layout: Dictionary) -> bool:
	return property_name.begins_with("_") and p_script_layout.exported.has(property_name)


## Resets the state for a new inspector pass.
func begin(p_show_internal: bool, p_script_layout: Dictionary) -> void:
	show_internal = p_show_internal
	script_layout = p_script_layout
	category = ""
	section_open = false
	_section_group = ""


## The inspector moved to another category. Its own header ends the Internal
## section, so no return header is needed.
func set_category(p_category: String) -> void:
	category = p_category
	section_open = false
	_section_group = ""


## Decides what to do with the next property of the pass.
func next(property_name: String) -> Action:
	var group: String = script_layout.groups.get(property_name, "")
	if is_internal(property_name, script_layout):
		if not show_internal:
			return Action.HIDE
		# A native group around an internal export gets a section of its own inside that group.
		if section_open and group == _section_group:
			return Action.PASS
		section_open = true
		_section_group = group
		return Action.OPEN
	if not section_open:
		return Action.PASS
	section_open = false
	# Only a public export in the same native group needs a bar back: the header
	# of a group or category that starts here already marks the end of ours.
	var same_group := _section_group == group
	_section_group = ""
	return Action.CLOSE if same_group else Action.PASS
