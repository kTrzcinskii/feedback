class_name TestLevel
extends Node2D

signal room_entered


## World Y below which the player dies.
@export var fall_limit_y: float = 360.0
## Delay in seconds before the room resets after a death.
@export var death_reset_delay: float = 0.35
## Room name shown on the HUD's title card.
@export var room_subtitle: String = "01  /  THE PROVING HALL"
## Extra room around the terrain before projectiles are out of bounds.
@export_range(0.0, 2000.0, 10.0, "suffix:px") var projectile_bounds_margin: float = 240.0
## Tutorial rooms: hits still land, but HP refills so practice never forces a restart. Pits still kill.
@export var infinite_health: bool = false

const _HUD_SCENE := preload("res://scenes/ui/hud.tscn")

@onready var player: PlayerCharacter = $CharacterBody2D as PlayerCharacter
@onready var spawn_point: Marker2D = get_node_or_null("SpawnPoint") as Marker2D

## The room's interface. Built from hud.tscn in _ready.
var hud: GameHUD = null
var _initial_spawn_pos: Vector2 = Vector2.ZERO
var _reset_pending: bool = false
var _reset_timer: float = 0.0
var _entry_consumable_slots: Array[PlayerCharacter.Item]
var _entry_credits := 0
var _projectile_bounds: Rect2 = Rect2()
var _bounds_ready: bool = false


func _ready() -> void:
	add_to_group("level")
	if spawn_point != null:
		_initial_spawn_pos = spawn_point.global_position
	elif player != null:
		_initial_spawn_pos = player.global_position

	var transition_service := get_node_or_null("/root/LevelTransition") as LevelTransitionService
	if transition_service != null:
		var transition: Dictionary = transition_service.consume_pending_transition()
		if not transition.is_empty():
			_apply_transition_spawn(transition)

	if player != null:
		_entry_credits = player.credits
		_entry_consumable_slots = player.consumable_slots.duplicate()

	hud = _HUD_SCENE.instantiate() as GameHUD
	hud.player = player
	hud.room_title = room_subtitle
	add_child(hud)
	# Deferred: the request arrives from a button while input is being handled.
	hud.restart_requested.connect(reset_room, CONNECT_DEFERRED)

	if player != null:
		player.player_died.connect(_on_player_died)
		if infinite_health:
			player.player_damaged.connect(_refill_health)
	room_entered.emit()


func _apply_transition_spawn(transition: Dictionary) -> void:
	if player == null:
		push_error("Cannot apply room transition: the destination room has no player.")
		return

	var target_start_id: StringName = transition.get("start_id", &"")
	var target_start: LevelStart = null
	for node in find_children("*", "Marker2D", true, false):
		if node is LevelStart and (node as LevelStart).start_id == target_start_id:
			target_start = node as LevelStart
			break
	if target_start == null:
		push_error("Room transition target start marker '%s' was not found." % target_start_id)
	else:
		_initial_spawn_pos = target_start.global_position
		player.reset_player_state(_initial_spawn_pos)
	player.credits = transition["credits"]
	player.consumable_slots.assign(transition["consumable_slots"])
	player.hp = clampi(int(transition.get("player_hp", player.max_hp)), 1, player.max_hp)


func _refill_health(_source: Object, hp_left: int) -> void:
	if hp_left > 0:
		player.hp = player.max_hp


func _physics_process(delta: float) -> void:
	# Bottomless pits, out of bounds etc. death (y grows down)
	if player != null and not _reset_pending and player.global_position.y > fall_limit_y:
		player.instant_kill(self)

	if _reset_pending:
		_reset_timer -= delta
		if _reset_timer <= 0.0:
			reset_room()


func reset_room() -> void:
	_reset_pending = false
	_reset_timer = 0.0
	hud.clear_pip_flash()

	for proj in get_tree().get_nodes_in_group("projectiles"):
		if is_instance_valid(proj):
			proj.queue_free()

	for node in get_tree().get_nodes_in_group("resettable"):
		if is_instance_valid(node) and node.has_method("reset_state"):
			node.call("reset_state")

	if player != null:
		player.reset_player_state(_initial_spawn_pos)
		player.consumable_slots.assign(_entry_consumable_slots)
		player.credits = _entry_credits
	room_entered.emit()


## Terrain union grown by the margin, computed once on first request.
func get_projectile_bounds() -> Rect2:
	if not _bounds_ready:
		var world := _compute_world_bounds()
		# No terrain found: leave bounds empty (disabled) instead of a box around the origin
		_projectile_bounds = world.grow(projectile_bounds_margin) if world.has_area() else Rect2()
		_bounds_ready = true
	return _projectile_bounds


func _compute_world_bounds() -> Rect2:
	var rect := Rect2()
	var found := false
	# owned=false: also count terrain inside instanced chunks
	for body in find_children("*", "StaticBody2D", true, false):
		for child in (body as Node).find_children("*", "CollisionShape2D", false, false):
			var collision := child as CollisionShape2D
			if collision == null or collision.shape == null:
				continue
			var shape_rect := _shape_world_rect(collision)
			if shape_rect.size == Vector2.ZERO:
				continue
			rect = shape_rect if not found else rect.merge(shape_rect)
			found = true
	return rect if found else rect


## AABB for rect/circle/segment shapes, others fall back to their origin.
func _shape_world_rect(collision: CollisionShape2D) -> Rect2:
	var xform: Transform2D = collision.get_global_transform()
	var shape := collision.shape
	if shape is RectangleShape2D:
		var half: Vector2 = (shape as RectangleShape2D).size * 0.5
		return _rect_from_corners(
				xform * Vector2(-half.x, -half.y),
				xform * Vector2(half.x, half.y))
	if shape is CircleShape2D:
		var r: float = (shape as CircleShape2D).radius
		var c: Vector2 = xform.origin
		return Rect2(c - Vector2.ONE * r, Vector2.ONE * r * 2.0)
	if shape is SegmentShape2D:
		var seg := shape as SegmentShape2D
		return _rect_from_corners(xform * seg.a, xform * seg.b)
	return Rect2(xform.origin, Vector2.ZERO)


static func _rect_from_corners(a: Vector2, b: Vector2) -> Rect2:
	var pos := Vector2(minf(a.x, b.x), minf(a.y, b.y))
	return Rect2(pos, (Vector2(maxf(a.x, b.x), maxf(a.y, b.y)) - pos).abs())


func _on_player_died(_source: Object) -> void:
	if _reset_pending:
		return
	_reset_pending = true
	_reset_timer = death_reset_delay
