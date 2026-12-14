class_name HealthPip
extends Control

## One point of health: a diamond tinted by the HUD.

const _SHAPE := preload("res://assets/ui/pip.svg")

## Fill colour. The outline is drawn dark, so the pip reads on any background.
var color: Color = Color.WHITE:
	set(value):
		color = value
		queue_redraw()


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _draw() -> void:
	draw_texture_rect(_SHAPE, Rect2(Vector2.ZERO, size), false, color)
