class_name ParryAura
extends ColorRect

const STATE_ACTIVE: StringName = &"active"
const STATE_COOLDOWN: StringName = &"cooldown"

@export_group("Aura Style")
## Glow colour while the parry window is open
@export var active_color: Color = Color(0.68, 0.45, 1.0, 0.95)
## Glow colour while it fades out after the parry
@export var cooldown_color: Color = Color(0.76, 0.62, 1.0, 0.9)
## Glow intensity while the parry window is open
@export_range(0.0, 1.0) var active_strength: float = 1.0
## Glow intensity right after the parry; it fades to nothing over the cooldown
@export_range(0.0, 1.0) var cooldown_strength: float = 0.85

var _player: PlayerCharacter = null
var _material: ShaderMaterial = null


func _ready() -> void:
	_player = get_parent() as PlayerCharacter
	_material = material as ShaderMaterial
	set_process(_player != null and _material != null)
	_update()


func _process(_delta: float) -> void:
	_update()


## What the glow shows right now, taken straight from the player's parry state:
## [code]{state: active}[/code] while the parry window is open,
## [code]{state: cooldown, progress: 0..1}[/code] while it fades out after the parry,
## or empty when nothing is shown: ready, dead, or not attached to a player.
func get_display() -> Dictionary:
	if _player == null or _player.is_dead:
		return {}
	if _player.is_parry_active():
		return {"state": STATE_ACTIVE, "progress": 0.0}
	if _player.is_parry_on_cooldown():
		return {"state": STATE_COOLDOWN, "progress": _player.get_cooldown_progress()}
	return {}


func _update() -> void:
	if _material == null:
		return
	var display := get_display()
	if display.is_empty():
		_material.set_shader_parameter("strength", 0.0)
		return
	if display["state"] == STATE_ACTIVE:
		_material.set_shader_parameter("aura_color", active_color)
		_material.set_shader_parameter("strength", active_strength)
	else:
		_material.set_shader_parameter("aura_color", cooldown_color)
		_material.set_shader_parameter("strength", cooldown_strength * (1.0 - display["progress"]))
