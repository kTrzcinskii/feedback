# Export Internal

Marks exported script variables as *internal* by giving them a leading underscore.
Internal exports are shown while you edit the scene that declares them and
disappear, header included, wherever that scene is instanced.

```gdscript
@export var speed := 200.0

@export var _mode := false
@export_range(0.0, 10.0, 0.5, "suffix:s") var _draw_time := 1.0
@export_enum("Easy", "Normal", "Hard") var _difficulty := 0

@export var health := 100
```

| Where you edit the node | Inspector |
| --- | --- |
| `player.tscn` opened on its own | `speed`, **Internal** › `_mode`, `_draw_time`, `_difficulty`, then a bar back to the script's category and `health`, all rows with their native editors |
| `game.tscn` with a `Player` instance | `speed`, `health` — nothing internal, no empty header |

Nested instances behave the same: every node below an instanced scene root,
nested instances and editable children included, hides its internal exports.

## The rule

An exported script variable is internal when its name begins with `_`.
Any export annotation works (`@export`, `@export_range`, `@export_enum`,
`@export_node_path`, `@export_custom`, ...), and exports inherited from a base
script count. The rule is only a naming convention: nothing is written into
hint strings, scenes or resources, so saved data and the running game are
unaffected. Rename a variable to opt out.

Things that keep working as usual: checkboxes, sliders, enums, resource and
node pickers, revert, keying, undo/redo. The plugin never builds an editor
itself; it only decides whether the inspector builds one, and draws two bars.

## Recommendations

- Keep `_` exports together, after your public exports and groups. That gives a
  single Internal section. A public export after one adds a second bar, titled
  with the script's category name, to return to the normal section.
- Don't put `_` exports inside `@export_group` / `@export_category` sections
  (see below). The plugin prints a warning in the Output panel when you do.
- Don't favorite them: favorited rows move into the Favorites section and would
  leave a header behind.

## How it works

`plugin.gd` registers `export_internal_inspector_plugin.gd`, an
`EditorInspectorPlugin` that answers two questions per inspector pass:

- *Is this node part of an instance?* `internal_export_context.gd` walks from
  the node up to `get_edited_scene_root()`. A `scene_file_path` along the way
  means the node belongs to an instanced scene. The edited scene root itself,
  nodes created in the edited scene, and nodes without an edited scene (the
  remote debugger) count as the original.
- *Is this property internal?* `internal_section_layout.gd` reads the script's
  export list (`Script.get_script_property_list()`), which also carries the
  `@export_group` entries, so it knows which exports sit in which native group.
  The usage flags the inspector passes to plugins would not do: they differ
  between `@tool` scripts and the placeholders the editor uses for scripts
  without `@tool`.

In the original scene the plugin calls `add_custom_control()` with an
"Internal" bar before the first internal row and lets the native editor through
(`_parse_property()` returns `false`). A public export right after the section
gets a bar with the enclosing category's name. When the section is followed by
a native group or category instead, that header already marks the end and no
bar is drawn. On an instance `_parse_property()` returns `true`, which
suppresses the editor entirely — nothing is built, so nothing can be left
behind. The bars (`internal_section_header.gd`) use the editor theme's category
stylebox and bold font, so they follow the chosen theme.

`internal_section_layout.gd` holds that per-pass state as pure logic and is
covered by a headless test.

### Why not simply `@export_group("Internal")`?

Checked against the Godot 4.7.2 source and in the running editor:

- `_parse_property()` returning `true` does suppress the default editor.
- Native group and category headers are created *before* any plugin is asked
  about a property, and the inspector only removes emptied sections while the
  user has favorited properties. Hiding every member of a native group leaves
  an empty, visible header behind. `EditorInspectorSection` and
  `EditorInspectorCategory` are not exposed to scripting, so a plugin cannot
  remove them either.
- `add_custom_control()` does not start a group: the native row of the property
  is appended right after the control, in the same container. The plugin relies
  on exactly that, and draws no native-section look-alike that could be left
  empty.

## Limitations

- Resources, multi-selections and the remote debugger have no scene context:
  their internal exports are always shown, under an Internal bar.
- A scene opened as an inherited scene counts as the original scene.
- The bars are static (no folding). Their look could only be verified headless
  for structure, not on screen.
- C# scripts following the `[Export] private _field;` convention would match
  too; the addon is written for GDScript.
- The return bar is titled with the script's category name, which is the file
  name for scripts without `class_name`.

## Tests

```sh
godot --headless --path . -s res://tests/export_internal_test.gd
godot --headless --editor --path . --script res://tests/export_internal_editor_test.gd
```

The first checks the rule, the instance detection and the layout decisions,
including the ones around native groups. The second opens the fixture scenes
in `tests/fixtures/export_internal/` the way the editor does and inspects the
Inspector it really builds for both situations in the table above, nested
instances, editable children and selection changes. It loads the plugin itself
when the project doesn't have it enabled. Quitting the editor from a script
makes the engine print "leaked" warnings at exit; the exit code is what matters.

Written and tested for Godot 4.7 (`_parse_category()` needs 4.1 or later).
