## Editor checks for the Export Internal addon: opens the fixture scenes the
## way the editor does and inspects the Inspector it really builds for them.
## Run: godot --headless --editor --path . --script res://tests/export_internal_editor_test.gd
## Quitting the editor from a script makes the engine print "leaked" warnings at
## exit; the exit code is what matters.
extends SceneTree

const FIXTURES := "res://tests/fixtures/export_internal/"
const PLUGIN_NAME := "export_internal"
## Names the inspector plugin gives its two header controls.
const HEADER_NAMES: PackedStringArray = ["InternalCategoryHeader", "CategoryReturnHeader"]
## Internal exports of the fixtures, by property name.
const INTERNAL_EXPORTS: PackedStringArray = ["_mode", "_draw_time", "_difficulty", "_patrol", "_show_hitbox"]
## Public exports of player.tscn.
const PLAYER_EXPORTS: PackedStringArray = ["speed", "health"]
## Number of checks the test performs; a runtime error inside a scenario would
## silently skip the rest of it, so the total is verified.
const EXPECTED_CHECKS := 75

var failures := 0
var _checks := 0
var _plugin: EditorPlugin = null


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	await _wait_for_editor()
	if not EditorInterface.is_plugin_enabled(PLUGIN_NAME):
		# Not enabled in the project settings: load it for this run only.
		_plugin = load("res://addons/export_internal/plugin.gd").new()
		root.add_child(_plugin)
		print("  note  %s enabled manually for this run" % PLUGIN_NAME)
		await process_frame

	await _test_original_scene()
	await _test_instanced_scene()
	await _test_nested_instances()
	await _test_selection_changes()
	await _test_editable_children()

	if _plugin != null:
		_plugin.queue_free()
		await process_frame
	if _checks != EXPECTED_CHECKS:
		failures += 1
		print("  FAIL  only %d of %d checks ran; a scenario aborted early" % [_checks, EXPECTED_CHECKS])
	print("export_internal_editor_test: %s (%d failure(s))" % ["FAIL" if failures else "OK", failures])
	quit(1 if failures else 0)


func _check(ok: bool, what: String) -> void:
	_checks += 1
	if not ok:
		failures += 1
	print(("  ok    " if ok else "  FAIL  ") + what)


## Scenario A: the scene that declares the exports shows them under "Internal".
func _test_original_scene() -> void:
	EditorInterface.open_scene_from_path(FIXTURES + "player.tscn")
	await _settle()
	var player := EditorInterface.get_edited_scene_root()
	_check(player != null and player.name == "Player", "A: player.tscn is open on its own")
	var entries := await _edit(player)

	_check(_has_row(entries, "speed") and _has_row(entries, "health"), "A: public exports are shown")
	for property in ["_mode", "_draw_time", "_difficulty"]:
		_check(_has_row(entries, property), "A: %s is shown in the original scene" % property)

	var difficulty := _row(entries, "_difficulty")
	_check(difficulty != null and difficulty.get_class() == "EditorPropertyEnum"
			and _options(difficulty) == PackedStringArray(["Easy", "Normal", "Hard"]),
			"A: the enum keeps its native editor and options")
	var draw_time := _row(entries, "_draw_time")
	_check(draw_time != null and draw_time.get_class() == "EditorPropertyFloat",
			"A: the ranged float keeps its native editor")

	var headers := _headers(entries)
	_check(headers == PackedStringArray(["Internal"]),
			"A: one Internal header, no return header (got %s)" % [headers])
	var speed := _index(entries, "row", "speed")
	var internal := _index(entries, "header", "Internal")
	var native_category := _index(entries, "category", "")
	_check(entries[internal]["node"].size.y == entries[native_category]["node"].size.y,
			"A: Internal header height matches a native category header")
	var mode := _index(entries, "row", "_mode")
	var last_internal := _index(entries, "row", "_difficulty")
	var health := _index(entries, "row", "health")
	_check(internal < mode and mode < last_internal and last_internal < speed
			and speed < health,
			"A: Internal header, moved internal rows, then public rows")


## Scenario B: an instance of that scene inside another one shows nothing internal.
func _test_instanced_scene() -> void:
	EditorInterface.open_scene_from_path(FIXTURES + "game.tscn")
	await _settle()
	var game := EditorInterface.get_edited_scene_root()
	_check(game != null and game.name == "Game", "B: game.tscn is open")
	var player := game.get_node("Player")
	_check(player.scene_file_path == FIXTURES + "player.tscn", "B: Player is an instance of player.tscn")
	var entries := await _edit(player)
	_check_instanced_layout(entries, "B", player, PLAYER_EXPORTS)


## What the Inspector must look like for a node that is part of an instance.
func _check_instanced_layout(entries: Array[Dictionary], label: String, node: Node,
		public_exports: PackedStringArray) -> void:
	for property in public_exports:
		_check(_has_row(entries, property), "%s: %s remains on %s" % [label, property, node.name])
	for property in INTERNAL_EXPORTS:
		_check(not _has_row(entries, property), "%s: %s is hidden on %s" % [label, property, node.name])
	_check(_headers(entries).is_empty(), "%s: no Internal or return header remains" % label)
	_check(not _has_kind_before(entries, "section", public_exports[0]) \
			and not _has_kind_before(entries, "section", public_exports[public_exports.size() - 1]),
			"%s: no stray group header among the script's exports" % label)


## Scenario C: nodes inside instances, nested instances included, hide too; the
## scene opened on its own shows them again.
func _test_nested_instances() -> void:
	var game := EditorInterface.get_edited_scene_root()
	_check(game.get_node("Enemy/Weapon").scene_file_path == FIXTURES + "weapon.tscn",
			"C: Weapon is an instance nested inside Enemy")
	var entries := await _edit(game.get_node("Enemy"))
	_check(_has_row(entries, "hit_points"), "C: the nested instance root keeps its public exports")
	_check(not _has_row(entries, "_patrol") and _headers(entries).is_empty(),
			"C: the nested instance root hides its internal export")

	entries = await _edit(game.get_node("Enemy/Weapon"))
	_check(_has_row(entries, "damage"), "C: the node inside the nested instance keeps its public exports")
	_check(not _has_row(entries, "_show_hitbox") and _headers(entries).is_empty(),
			"C: the node inside the nested instance hides its internal export")

	EditorInterface.open_scene_from_path(FIXTURES + "weapon.tscn")
	await _settle()
	var weapon := EditorInterface.get_edited_scene_root()
	entries = await _edit(weapon)
	_check(_has_row(entries, "damage") and _has_row(entries, "_show_hitbox"),
			"C: weapon.tscn opened on its own shows its internal export")
	var headers := _headers(entries)
	_check(headers == PackedStringArray(["Internal"]), "C: one Internal header, no return header (got %s)" % [headers])
	_check(_index(entries, "header", "Internal") < _index(entries, "row", "_show_hitbox")
			and _index(entries, "row", "_show_hitbox") < _index(entries, "row", "damage"),
			"C: the Internal header and moved internal row are before damage")


## Selecting other nodes back and forth must give the same layout every time.
func _test_selection_changes() -> void:
	EditorInterface.open_scene_from_path(FIXTURES + "game.tscn")
	await _settle()
	var game := EditorInterface.get_edited_scene_root()
	var player := game.get_node("Player")
	var enemy := game.get_node("Enemy")

	var entries := await _edit(player, false)
	_check_instanced_layout(entries, "selection", player, PLAYER_EXPORTS)
	entries = await _edit(enemy, false)
	_check_instanced_layout(entries, "selection", enemy, PackedStringArray(["hit_points"]))
	entries = await _edit(game, false)
	_check(_headers(entries).is_empty() and _has_kind(entries, "row", "script"),
			"selection: the scene root without a script is untouched")
	entries = await _edit(player, false)
	_check_instanced_layout(entries, "selection", player, PLAYER_EXPORTS)


## Scenario D: editable children expose the nodes of an instance, not its
## internal exports; open the scene itself to edit those.
func _test_editable_children() -> void:
	var game := EditorInterface.get_edited_scene_root()
	var enemy := game.get_node("Enemy")
	var weapon := enemy.get_node("Weapon")
	enemy.set_editable_instance(weapon, true)
	_check(weapon.owner == enemy, "D: Weapon belongs to the Enemy instance")
	var entries := await _edit(weapon)
	_check_instanced_layout(entries, "D", weapon, PackedStringArray(["damage"]))


## The editor enables the project's plugins only once its first filesystem scan
## is done, which can take a moment after the script starts.
func _wait_for_editor() -> void:
	var settled := 0
	for i in 600:
		await process_frame
		if EditorInterface.get_resource_filesystem().is_scanning():
			continue
		if EditorInterface.is_plugin_enabled(PLUGIN_NAME):
			break
		settled += 1
		if settled >= 30:  # The scan is done and the plugin did not come: it is not enabled.
			break
	await process_frame


## Lets the editor finish opening the scene.
func _settle() -> void:
	for i in 3:
		await process_frame


## Shows `node` in the Inspector and returns what was built for it.
func _edit(node: Node, clear_first := true) -> Array[Dictionary]:
	var inspector := EditorInterface.get_inspector()
	if clear_first:
		inspector.edit(null)
	EditorInterface.edit_node(node)
	# The inspector may rebuild once more on the following frame.
	await process_frame
	await process_frame
	_check(inspector.get_edited_object() == node, "inspector shows %s" % node.name)
	return _collect(inspector)


## Walks the inspector in display order. Each entry is {kind, name, node} with
## kind "row" (property editor), "header" (plugin header), "section" (native
## group) or "category" (native category).
func _collect(inspector: Node) -> Array[Dictionary]:
	var entries: Array[Dictionary] = []
	_walk(inspector, entries)
	return entries


func _walk(node: Node, entries: Array[Dictionary]) -> void:
	var kind := ""
	var label := ""
	if node is EditorProperty:
		kind = "row"
		label = node.get_edited_property()
	elif node is PanelContainer and HEADER_NAMES.has(String(node.name)):
		kind = "header"
		label = node.get("title")
	elif node.get_class() == "EditorInspectorSection":
		kind = "section"
	elif node.get_class() == "EditorInspectorCategory":
		kind = "category"
	if kind != "":
		entries.append({"kind": kind, "name": label, "node": node})
		if kind == "row":
			return  # The editor's own widgets are not part of the layout.
	for child in node.get_children():
		_walk(child, entries)


func _has_kind(entries: Array[Dictionary], kind: String, label: String) -> bool:
	return _index(entries, kind, label) != -1


func _has_kind_before(entries: Array[Dictionary], kind: String, label: String) -> bool:
	var limit := _index(entries, "row", label)
	for i in limit:
		if entries[i]["kind"] == kind:
			return true
	return false


func _has_row(entries: Array[Dictionary], property: String) -> bool:
	return _has_kind(entries, "row", property)


func _row(entries: Array[Dictionary], property: String) -> EditorProperty:
	var index := _index(entries, "row", property)
	return entries[index]["node"] if index != -1 else null


func _headers(entries: Array[Dictionary]) -> PackedStringArray:
	var titles := PackedStringArray()
	for entry in entries:
		if entry["kind"] == "header":
			titles.append(entry["name"])
	return titles


func _index(entries: Array[Dictionary], kind: String, label: String) -> int:
	for i in entries.size():
		if entries[i]["kind"] == kind and entries[i]["name"] == label:
			return i
	return -1


## Texts of the OptionButton inside a native enum editor.
func _options(editor_property: Node) -> PackedStringArray:
	var option_button := _find_option_button(editor_property)
	var texts := PackedStringArray()
	if option_button != null:
		for i in option_button.item_count:
			texts.append(option_button.get_item_text(i))
	return texts


func _find_option_button(node: Node) -> OptionButton:
	if node is OptionButton:
		return node
	for child in node.get_children():
		var found := _find_option_button(child)
		if found != null:
			return found
	return null
