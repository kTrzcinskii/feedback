@tool
extends Node2D

const DIRECTION_VECTORS := [
	Vector2.RIGHT,
	Vector2.LEFT,
	Vector2.UP,
	Vector2.DOWN,
]
const PATH_COLOR := Color(0.55, 0.62, 0.72, 0.5)

var _rest_spot: Vector2 = Vector2.ZERO

func _ready() -> void:
	_rest_spot = global_position
	queue_redraw()


func _process(_delta: float) -> void:
	if Engine.is_editor_hint():
		queue_redraw()
	else:
		global_position = _rest_spot


func _draw() -> void:
	var dummy := get_parent() as Node2D
	if dummy == null:
		return
	var direction: Vector2 = DIRECTION_VECTORS[int(dummy.get("strike_direction"))]
	var path_end: Vector2 = direction * float(dummy.get("strike_distance"))
	draw_dashed_line(Vector2.ZERO, path_end, PATH_COLOR, 2.0, 10.0)
	var tip_a: Vector2 = path_end - direction * 12.0 + direction.orthogonal() * 6.0
	var tip_b: Vector2 = path_end - direction * 12.0 - direction.orthogonal() * 6.0
	draw_line(path_end, tip_a, PATH_COLOR, 2.0)
	draw_line(path_end, tip_b, PATH_COLOR, 2.0)
