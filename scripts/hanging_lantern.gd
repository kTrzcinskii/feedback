class_name HangingLantern
extends Node2D

## Decorative lantern on a chain. Place the node at the ceiling; it sways and flickers around that point.

@export var chain_length: float = 320.0
@export_range(0.0, 10.0, 0.1, "radians_as_degrees") var sway: float = deg_to_rad(1.4)
@export var sway_period: float = 5.0

var _time: float = 0.0
var _glow_alpha: float = 0.0

@onready var _glow: Sprite2D = $Lantern/Glow


func _ready() -> void:
	var chain := $Chain as Sprite2D
	chain.region_rect.size.y = chain_length
	($Lantern as Node2D).position.y = chain_length
	_glow_alpha = _glow.modulate.a
	# Neighbouring lanterns must not swing in step
	_time = global_position.x * 0.013


func _process(delta: float) -> void:
	_time += delta
	rotation = sin(_time * TAU / sway_period) * sway
	_glow.modulate.a = _glow_alpha * (0.88 + 0.08 * sin(_time * 7.3) + 0.04 * sin(_time * 17.9))
