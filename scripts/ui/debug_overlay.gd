extends CanvasLayer

## Development telemetry. Hidden until ToggleDebugOverlay is pressed and, in release
## exports, absent altogether (GameHUD decides whether to load it). It keeps updating
## and stays toggleable while the tree is paused.

const TOGGLE_ACTION := &"ToggleDebugOverlay"

## Player the readout describes.
var player: PlayerCharacter
## Name of the room, shown in the first line.
var room_title: String = ""

@onready var _room: Label = %Room
@onready var _health: Label = %Health
@onready var _velocity: Label = %Velocity
@onready var _performance: Label = %Performance
@onready var _parry: Label = %Parry
@onready var _aim: Label = %Aim
@onready var _range: Label = %Range
@onready var _cooldown: Label = %Cooldown


func _ready() -> void:
	visible = false
	_room.text = "" if room_title.is_empty() else "ROOM  %s" % room_title


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed(TOGGLE_ACTION):
		visible = not visible
		get_viewport().set_input_as_handled()


func _process(_delta: float) -> void:
	if visible and player != null:
		_refresh()


func _refresh() -> void:
	var ch: float = maxf(1.0, player.character_height)
	var vel_ch: Vector2 = player.velocity / ch
	var state: String = "GROUNDED" if player.is_on_floor() else "AIRBORNE"
	if player.is_invulnerable():
		state = "INVULNERABLE %.2fs" % player.invulnerability_timer
	_health.text = "HP    %d / %d   %s" % [player.hp, player.max_hp, state]
	_velocity.text = "VEL   %.0f, %.0f px/s   %.1f, %.1f CH/s" % [
		player.velocity.x, player.velocity.y, vel_ch.x, vel_ch.y,
	]
	_performance.text = "FPS   %d   PHYSICS %d Hz" % [
		Engine.get_frames_per_second(), Engine.physics_ticks_per_second,
	]
	_parry.text = "PARRY %s  %.2fs" % [player.get_parry_state_name(), player.parry_timer]
	_aim.text = "AIM   %s  LOCK %s" % [
		_format_dir(player.get_aim_direction_preview()), _format_dir(player.parry_direction),
	]
	_range.text = "RANGE %.1f CH  ±%.1f°" % [player.parry_hitbox_range_ch, player.parry_angular_coverage_deg]
	_cooldown.text = "CD    SUCCESS %.2fs  /  MISS %.2fs" % [
		player.parry_success_cooldown, player.parry_cooldown,
	]


static func _format_dir(d: Vector2) -> String:
	var n: Vector2 = d.normalized()
	return "(%.2f, %.2f)" % [n.x, n.y]
