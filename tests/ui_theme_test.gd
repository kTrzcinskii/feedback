## The UI theme resolves: bundled fonts, every variation has its base, every textured frame fits its margins.
## Run: godot --headless --path . -s res://tests/ui_theme_test.gd
extends SceneTree

const THEME_PATH := "res://assets/ui/hud_theme.tres"

## Variations the scenes rely on, with the type each one extends.
const VARIATIONS := {
	&"HudPanel": &"PanelContainer",
	&"InsetPanel": &"PanelContainer",
	&"DialoguePanel": &"PanelContainer",
	&"PortraitFrame": &"PanelContainer",
	&"Keycap": &"PanelContainer",
	&"PrimaryButton": &"Button",
	&"MenuPrimaryButton": &"Button",
	&"MenuEntry": &"Button",
	&"PromptButton": &"Button",
	&"SlotButton": &"Button",
	&"HeadingLabel": &"Label",
	&"KeyLabel": &"Label",
	&"TitleLabel": &"Label",
	&"TitleCardLabel": &"Label",
	&"HintLabel": &"Label",
	&"CreditLabel": &"Label",
	&"NoticeLabel": &"Label",
	&"HealthPips": &"HBoxContainer",
}

## Style boxes that must be textured nine-slices: [type, style, item].
const TEXTURED := [
	[&"Button", &"normal"], [&"Button", &"hover"], [&"Button", &"pressed"], [&"Button", &"disabled"],
	[&"Panel", &"panel"], [&"PanelContainer", &"panel"],
	[&"HudPanel", &"panel"], [&"InsetPanel", &"panel"], [&"DialoguePanel", &"panel"],
	[&"PortraitFrame", &"panel"], [&"Keycap", &"panel"],
	[&"PrimaryButton", &"normal"], [&"MenuEntry", &"normal"], [&"PromptButton", &"normal"],
	[&"SlotButton", &"normal"],
]

var failures: int = 0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var theme := load(THEME_PATH) as Theme
	_check(ProjectSettings.get_setting("gui/theme/custom", "") == THEME_PATH, "theme: registered project-wide")
	_check(theme != null, "theme: loads")
	if theme == null:
		_finish()
		return

	var body := theme.default_font
	_check(body is FontFile and body.get_font_name().contains("Chakra Petch"),
			"theme: the body face is the bundled Chakra Petch")
	var display := theme.get_font(&"font", &"TitleLabel")
	_check(display is FontFile and display.get_font_name().contains("Cinzel"),
			"theme: titles use the bundled Cinzel")
	_check(theme.get_font(&"font", &"HeadingLabel") != body, "theme: headings use their own weight")

	for variation: StringName in VARIATIONS:
		_check(theme.get_type_variation_base(variation) == VARIATIONS[variation],
				"theme: %s extends %s" % [variation, VARIATIONS[variation]])

	for entry: Array in TEXTURED:
		var box := theme.get_stylebox(entry[1], entry[0]) as StyleBoxTexture
		var label := "%s/%s" % [entry[0], entry[1]]
		_check(box != null and box.texture != null, "theme: %s is a textured frame" % label)
		if box == null or box.texture == null:
			continue
		_check(box.texture_margin_left + box.texture_margin_right <= box.texture.get_width()
				and box.texture_margin_top + box.texture_margin_bottom <= box.texture.get_height(),
				"theme: %s margins fit inside its texture" % label)

	for button_type: StringName in [
		&"Button", &"PrimaryButton", &"MenuPrimaryButton", &"MenuEntry", &"PromptButton", &"SlotButton",
	]:
		_check(theme.get_stylebox(&"focus", button_type) == theme.get_stylebox(&"hover", button_type),
				"theme: %s focus matches hover" % button_type)
	_check(theme.get_color(&"font_focus_color", &"Button")
			== theme.get_color(&"font_hover_color", &"Button"), "theme: focus font matches hover")
	_check(theme.get_color(&"full", &"HealthPips") != theme.get_color(&"empty", &"HealthPips"),
			"theme: full and empty health pips differ")
	_finish()


func _finish() -> void:
	print("ui_theme_test: %s (%d failure(s))" % ["FAIL" if failures else "OK", failures])
	quit(1 if failures else 0)


func _check(ok: bool, description: String) -> void:
	if not ok:
		failures += 1
	print(("  ok   " if ok else "  FAIL ") + description)
