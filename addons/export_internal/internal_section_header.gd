## A header drawn like a native inspector category (same background, bold
## centered title). The inspector plugin uses it for its own "Internal" category
## and for the bar that returns to the enclosing category afterwards.
@tool
extends PanelContainer

## Bold centered title of the bar.
var title := "":
	set(value):
		title = value
		if _label != null:
			_label.text = value

## Whether to show the small lock icon beside the title.
var show_icon := false:
	set(value):
		show_icon = value
		if _icon != null:
			_icon.visible = value

var _label: Label = null
var _icon: TextureRect = null
var _row: HBoxContainer = null
var _applying_theme := false


func _init() -> void:
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	mouse_filter = Control.MOUSE_FILTER_PASS


func _ready() -> void:
	var center := CenterContainer.new()
	center.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	add_child(center)
	var row := HBoxContainer.new()
	_row = row
	center.add_child(row)
	_icon = TextureRect.new()
	_icon.name = "Icon"
	_icon.custom_minimum_size = Vector2(14, 14)
	_icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_icon.visible = show_icon
	row.add_child(_icon)
	_label = Label.new()
	_label.name = "Title"
	_label.text = title
	_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	row.add_child(_label)
	theme_changed.connect(_apply_theme)
	_apply_theme()


## Uses the editor theme so the bar follows the chosen editor theme. Theme
## overrides fire `theme_changed` again, hence the guard.
func _apply_theme() -> void:
	if _applying_theme or _label == null:
		return
	_applying_theme = true
	var stylebox := get_theme_stylebox("bg", "EditorInspectorCategory").duplicate()
	stylebox.set_content_margin_all(0)
	add_theme_stylebox_override("panel", stylebox)
	_row.add_theme_constant_override("separation", 0)
	if _icon != null:
		_icon.texture = get_theme_icon("Lock", "EditorIcons")
	_label.add_theme_font_override("font", get_theme_font("bold", "EditorFonts"))
	_label.add_theme_font_size_override("font_size", get_theme_font_size("bold_size", "EditorFonts"))
	_label.add_theme_color_override("font_color", get_theme_color("font_color", "Tree"))
	_applying_theme = false
