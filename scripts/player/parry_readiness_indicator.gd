class_name ParryReadinessIndicator
extends Node2D

@export_group("Ring Style")
@export var ring_radius_px: float = 54.0
@export var ring_width_px: float = 3.0
@export var ready_color: Color = Color(0.62, 0.83, 1.0, 0.5)
@export var active_color: Color = Color(0.68, 0.45, 1.0, 0.95)
@export var cooldown_color: Color = Color(1.0, 0.62, 0.28, 0.9)
@export var cooldown_track_alpha: float = 0.22

var _player: PlayerCharacter = null


func _ready() -> void:
	_player = get_parent() as PlayerCharacter
	set_process(_player != null)


func _process(_delta: float) -> void:
	queue_redraw()


func _draw() -> void:
	if _player == null or _player.is_dead:
		return
	var center := Vector2(0.0, -_player.character_height * 0.47)
	if _player.is_parry_active():
		var pulse: float = 0.8 + 0.2 * absf(sin(Time.get_ticks_msec() * 0.02))
		draw_arc(center, ring_radius_px, 0.0, TAU, 64,
				Color(active_color, active_color.a * pulse), ring_width_px + 1.5)
	elif _player.is_parry_on_cooldown():
		var total: float = maxf(1e-6, _player.parry_cooldown)
		var charged: float = clampf(1.0 - _player.parry_timer / total, 0.0, 1.0)
		draw_arc(center, ring_radius_px, 0.0, TAU, 64,
				Color(cooldown_color, cooldown_track_alpha), 1.0)
		if charged > 0.0:
			draw_arc(center, ring_radius_px, -PI * 0.5, -PI * 0.5 + TAU * charged, 64,
					cooldown_color, ring_width_px)
	else:
		draw_arc(center, ring_radius_px, 0.0, TAU, 64, ready_color, ring_width_px)
