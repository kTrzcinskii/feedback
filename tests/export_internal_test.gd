## Headless checks for the Export Internal addon: the "_"-prefix rule, the
## scene-instance detection and the per-pass layout decisions.
## Run: godot --headless --path . -s res://tests/export_internal_test.gd
extends SceneTree

const Context := preload("res://addons/export_internal/internal_export_context.gd")
const Layout := preload("res://addons/export_internal/internal_section_layout.gd")
const PLAYER_SCRIPT := preload("res://tests/fixtures/export_internal/player.gd")
const ARMORED_PLAYER_SCRIPT := preload("res://tests/fixtures/export_internal/armored_player.gd")
const GUARD_SCRIPT := preload("res://tests/fixtures/export_internal/guard.gd")

## Number of checks the test performs; a runtime error in one of the test
## functions would silently skip the rest, so the total is verified.
const EXPECTED_CHECKS := 47

var failures := 0
var _checks := 0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	_test_rule()
	_test_context()
	_test_layout_on_instance()
	_test_layout_in_original_scene()
	_test_layout_around_native_groups()
	if _checks != EXPECTED_CHECKS:
		failures += 1
		print("  FAIL  only %d of %d checks ran; a test function aborted early" % [_checks, EXPECTED_CHECKS])
	print("export_internal_test: %s (%d failure(s))" % ["FAIL" if failures else "OK", failures])
	quit(1 if failures else 0)


func _check(ok: bool, what: String) -> void:
	_checks += 1
	if not ok:
		failures += 1
	print(("  ok    " if ok else "  FAIL  ") + what)


## The exports are read from the script; "_"-prefixed ones are internal.
func _test_rule() -> void:
	var player := CharacterBody2D.new()
	player.set_script(PLAYER_SCRIPT)
	var layout := Layout.read_script(player)
	_check(layout.exported.has_all(["speed", "health", "_mode", "_draw_time", "_difficulty"]),
			"rule: the script's exported variables are listed")
	_check(Layout.is_internal("_mode", layout), "rule: '_' prefix marks an export internal")
	_check(not Layout.is_internal("speed", layout), "rule: regular exports stay public")
	_check(not Layout.is_internal("mode_", layout), "rule: only a leading '_' counts")
	_check(not Layout.is_internal("_from_property_list", layout),
			"rule: a '_' prefix alone is not enough, the variable must be exported")

	var armored := CharacterBody2D.new()
	armored.set_script(ARMORED_PLAYER_SCRIPT)
	layout = Layout.read_script(armored)
	_check(layout.exported.has("_shield") and layout.exported.has("_mode"),
			"rule: exports inherited from a base script count as well")

	var plain := Node2D.new()
	_check(Layout.read_script(plain).exported.is_empty(), "rule: objects without a script export nothing")
	plain.free()
	armored.free()
	player.free()


## The instance check follows the editor's own markers: scene_file_path on the
## root of every instanced scene, with the edited scene root as the boundary.
func _test_context() -> void:
	var game := Node2D.new()
	root.add_child(game)
	game.scene_file_path = "res://game.tscn"  # Saved scenes carry their path on the root.
	var lobby := Node2D.new()  # Created inside the edited scene.
	game.add_child(lobby)
	var player := CharacterBody2D.new()  # Root of an instanced scene.
	player.scene_file_path = "res://player.tscn"
	game.add_child(player)
	var hitbox := Node2D.new()  # Node inside the instance, as with editable children.
	player.add_child(hitbox)
	var enemy := CharacterBody2D.new()  # Instance containing another instance.
	enemy.scene_file_path = "res://enemy.tscn"
	game.add_child(enemy)
	var weapon := Node2D.new()
	weapon.scene_file_path = "res://weapon.tscn"
	enemy.add_child(weapon)
	var stray := Node2D.new()  # Not in the tree.

	_check(not Context.is_instanced(game, game), "context: the edited scene root is the original scene")
	_check(not Context.is_instanced(lobby, game), "context: nodes of the edited scene are not instanced")
	_check(Context.is_instanced(player, game), "context: an instanced scene root is instanced")
	_check(Context.is_instanced(hitbox, game), "context: nodes inside an instance belong to it")
	_check(Context.is_instanced(enemy, game), "context: nested instance roots are instanced")
	_check(Context.is_instanced(weapon, game), "context: nodes inside nested instances are instanced")
	_check(not Context.is_instanced(player, null), "context: without an edited scene nothing is instanced")
	_check(not Context.is_instanced(stray, game), "context: nodes outside the edited scene are not instanced")
	_check(not Context.is_instanced(null, game), "context: objects that are no nodes are never instanced")
	_check(Context.edited_scene_root(null) == null, "context: no node, no edited scene")
	_check(Context.edited_scene_root(stray) == null, "context: nodes outside the tree have no edited scene")
	_check(Context.edited_scene_root(player) == null, "context: outside the editor there is no edited scene")

	stray.free()
	root.remove_child(game)
	game.free()


## On an instance every internal export is suppressed and nothing is ever drawn.
func _test_layout_on_instance() -> void:
	var layout := Layout.new()
	layout.begin(false, {"exported": {"speed": true, "_mode": true, "_draw": true, "health": true}, "groups": {}})
	_check(layout.next("speed") == Layout.Action.PASS, "instance: public exports pass")
	_check(layout.next("_mode") == Layout.Action.HIDE, "instance: internal exports are hidden")
	_check(layout.next("_draw") == Layout.Action.HIDE, "instance: ...every one of them")
	_check(layout.next("_unrelated") == Layout.Action.PASS, "instance: other properties pass")
	_check(layout.next("health") == Layout.Action.PASS, "instance: no header closes a hidden section")


## In the original scene the internal exports open one "Internal" section, which
## closes again before the next public export.
func _test_layout_in_original_scene() -> void:
	var layout := Layout.new()
	layout.begin(true, {"exported": {"speed": true, "_mode": true, "_draw": true, "health": true, "_extra": true},
			"groups": {}})
	layout.set_category("player.gd")
	_check(layout.next("speed") == Layout.Action.PASS, "scene: public exports pass")
	_check(layout.next("_mode") == Layout.Action.OPEN, "scene: the first internal export opens the section")
	_check(layout.next("_draw") == Layout.Action.PASS, "scene: following internal exports need no header")
	_check(layout.next("health") == Layout.Action.CLOSE, "scene: a public export closes the section")
	_check(layout.next("armor") == Layout.Action.PASS, "scene: nothing closes twice")
	_check(layout.next("_extra") == Layout.Action.OPEN, "scene: a later internal export reopens the section")

	layout.set_category("CharacterBody2D")
	_check(not layout.section_open, "scene: the next category closes the section without a return header")
	_check(layout.next("motion_mode") == Layout.Action.PASS, "scene: the next category's rows pass untouched")
	_check(layout.category == "CharacterBody2D", "scene: the enclosing category is tracked for the return header")


## Native groups are read from the script: a group header already marks the end
## of an Internal section, so no bar is drawn across one.
func _test_layout_around_native_groups() -> void:
	var guard := Node2D.new()
	guard.set_script(GUARD_SCRIPT)
	var script_layout := Layout.read_script(guard)
	guard.free()
	_check(script_layout.groups == {"damage": "Combat", "block_chance": "Block", "_block_fx": "Block",
			"vision_range": "Vision"},
			"groups: plain groups last until the next one, prefixed ones until a name outside the prefix")
	_check(script_layout.exported.has_all(["damage", "_verbose", "guard_speed", "block_chance", "_block_fx",
			"block_time", "_alert", "alert_cooldown", "vision_range", "_scout", "vision_debug", "health"]),
			"groups: every export is listed")

	var layout := Layout.new()
	layout.begin(true, script_layout)
	layout.set_category("guard.gd")
	_check(layout.next("damage") == Layout.Action.PASS, "groups: nothing happens for a public export")
	_check(layout.next("_verbose") == Layout.Action.OPEN, "groups: the first internal export opens the section")
	_check(layout.next("guard_speed") == Layout.Action.CLOSE, "groups: a public export closes it")
	_check(layout.next("block_chance") == Layout.Action.PASS, "groups: a public export inside a group passes")
	_check(layout.next("_block_fx") == Layout.Action.OPEN, "groups: an internal export opens a section inside the group")
	_check(layout.next("block_time") == Layout.Action.PASS,
			"groups: the group's end already closed it, so no bar is drawn afterwards")
	_check(layout.next("_alert") == Layout.Action.OPEN, "groups: the next internal export opens it again")
	_check(layout.next("alert_cooldown") == Layout.Action.CLOSE, "groups: a public export closes it")
	_check(layout.next("vision_range") == Layout.Action.PASS,
			"groups: a group starting right after the section needs no bar either")
	_check(layout.next("_scout") == Layout.Action.OPEN,
			"groups: a name outside the prefix ends the prefixed group and opens an ungrouped section")
	_check(layout.next("vision_debug") == Layout.Action.CLOSE, "groups: a public export closes it")
	_check(layout.next("health") == Layout.Action.PASS, "groups: nothing closes twice")
