class_name Merchant
extends Area2D

@export_multiline var dialogue: String = ""
@export_range(0, 99) var tonics := 3
@export_range(0, 99) var shields := 1

@onready var _initial_tonics := tonics
@onready var _initial_shields := shields
@onready var _traveller: Sprite2D = $Traveller
var _evaporation: Tween


func _ready() -> void:
	reset_state()


func sell(item: PlayerCharacter.Item) -> void:
	if item == PlayerCharacter.Item.TONIC and tonics > 0:
		tonics -= 1
	elif item == PlayerCharacter.Item.SHIELD and shields > 0:
		shields -= 1
	else:
		return

	if tonics + shields == 0:
		monitoring = false
		_evaporation = create_tween().set_parallel()
		_evaporation.tween_property(_traveller.material, "shader_parameter/progress", 1.0, 0.9)
		_evaporation.tween_property(_traveller, "position:y", -32.0, 0.9).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		_evaporation.chain().tween_callback(hide)


func reset_state() -> void:
	if _evaporation:
		_evaporation.kill()
	_traveller.position.y = 0.0
	_traveller.material.set_shader_parameter("progress", 0.0)
	tonics = _initial_tonics
	shields = _initial_shields
	visible = tonics + shields > 0
	monitoring = visible
