class_name RevealLabels
extends Node2D

## Hides its Label children until the player reaches them, then fades each one in for good.

## How far left of a label the player can be when it starts to appear.
@export var reach: float = 160.0
@export var fade_duration: float = 0.7
## Delay between labels revealed together, so a title appears before its details.
@export var stagger: float = 0.35

const _RISE: float = 14.0

var _hidden: Array[Label] = []


func _ready() -> void:
	for child in get_children():
		if child is Label:
			(child as Label).modulate.a = 0.0
			_hidden.append(child as Label)


func _physics_process(_delta: float) -> void:
	var player := get_tree().get_first_node_in_group("player") as Node2D
	if player == null:
		return
	var delay := 0.0
	for label: Label in _hidden.duplicate():
		if player.global_position.x >= label.global_position.x - reach:
			_hidden.erase(label)
			_reveal(label, delay)
			delay += stagger
	set_physics_process(not _hidden.is_empty())


func _reveal(label: Label, delay: float) -> void:
	var rest_y: float = label.position.y
	label.position.y = rest_y + _RISE
	var tween := label.create_tween().set_parallel().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	tween.tween_property(label, "modulate:a", 1.0, fade_duration).set_delay(delay)
	tween.tween_property(label, "position:y", rest_y, fade_duration).set_delay(delay)
