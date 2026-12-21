class_name Statue
extends CharacterBody3D
## A plaster statue. It is frozen while the player SEES it and (by default) it is LIT.
##   Seen: at least one sight point is inside the camera view with nothing blocking the line from the camera.
##   Lit:  that same point is in the flashlight beam, or the statue stands in an enabled LightZone.
## While not frozen it walks toward the player on the navmesh. Each time it unfreezes it snaps to a new
## pose, so the player never sees it mid-step. Touching the player while free kills them.

signal frozen_changed(frozen: bool)
signal caught_player(player: Player)

@export_group("Rules")
## true = the plan's rule (frozen only when seen AND lit).
## false = "weeping angel" rule (frozen whenever seen, even in the dark).
@export var require_light := true
## Layers that block the player's view: statue (2), world (3) and light_blocker (5).
@export_flags_3d_physics var sight_mask := 2 | 4 | 16

@export_group("Movement")
@export var move_speed := 3.5 ## The player walks at 3.0.
@export var turn_speed := 10.0
@export var repath_interval := 0.2
@export var active := true ## Set false to keep the statue still (cutscenes, tests).

@export_group("Debug")
## Tint the statue blue when frozen and red when free to move (for test levels).
@export var debug_tint := false

var is_seen := false
var is_lit := false
var is_frozen := false
var current_pose := 0

var _player: Player
var _sight_points: Array[Node3D] = []
var _poses: Array[Node3D] = []
var _tint_frozen: StandardMaterial3D
var _tint_free: StandardMaterial3D
var _gravity: float = ProjectSettings.get_setting("physics/3d/default_gravity")
var _repath_timer := 0.0
var _has_caught := false

@onready var _mesh_root: Node3D = $Mesh
@onready var _agent: NavigationAgent3D = $NavigationAgent3D
@onready var _touch_area: Area3D = $TouchArea


func _ready() -> void:
	add_to_group("statue")
	for child in $SightPoints.get_children():
		if child is Node3D:
			_sight_points.append(child)
	var poses_node := get_node_or_null("Mesh/Poses")
	if poses_node:
		for child in poses_node.get_children():
			if child is Node3D:
				_poses.append(child)
	_show_pose(0)
	if debug_tint:
		_tint_frozen = StandardMaterial3D.new()
		_tint_frozen.albedo_color = Color(0.55, 0.7, 1.0)
		_tint_free = StandardMaterial3D.new()
		_tint_free.albedo_color = Color(1.0, 0.45, 0.4)
	_apply_tint()


func _physics_process(delta: float) -> void:
	update_visibility()
	_update_movement(delta)
	_check_touch()


## Recomputes is_seen / is_lit / is_frozen. Called every physics frame.
func update_visibility() -> void:
	var seen := false
	var lit_by_flashlight := false
	var frozen := false
	var player := _get_player()
	var zone_lit := is_in_light_zone()

	if player:
		var camera := player.get_camera()
		var flashlight := player.get_flashlight()
		var exclude: Array[RID] = [get_rid(), player.get_rid()]
		var space := get_world_3d().direct_space_state
		for point_node in _sight_points:
			var point := point_node.global_position
			var point_lit := flashlight != null and flashlight.illuminates(point, exclude)
			lit_by_flashlight = lit_by_flashlight or point_lit
			if not _camera_sees(camera, point, space, exclude):
				continue
			seen = true
			if zone_lit or point_lit or not require_light:
				frozen = true
				break

	is_seen = seen
	is_lit = zone_lit or lit_by_flashlight
	if frozen != is_frozen:
		is_frozen = frozen
		if not is_frozen:
			_next_pose()
		_apply_tint()
		frozen_changed.emit(is_frozen)


func is_in_light_zone() -> bool:
	for zone in get_tree().get_nodes_in_group("light_zone"):
		if zone is LightZone and zone.lights_body(self):
			return true
	return false


func _update_movement(delta: float) -> void:
	if not is_on_floor():
		velocity.y -= _gravity * delta
	else:
		velocity.y = 0.0

	var player := _get_player()
	var can_move := active and not is_frozen and player != null and not player.is_dead
	if not can_move:
		velocity.x = 0.0
		velocity.z = 0.0
		move_and_slide()
		return

	_repath_timer -= delta
	if _repath_timer <= 0.0:
		_repath_timer = repath_interval
		_agent.target_position = player.global_position

	var next := _agent.get_next_path_position()
	var to_next := next - global_position
	to_next.y = 0.0
	if to_next.length() < 0.05:
		# No path yet (navmesh not ready): head straight for the player.
		to_next = player.global_position - global_position
		to_next.y = 0.0
	var direction := to_next.normalized()
	velocity.x = direction.x * move_speed
	velocity.z = direction.z * move_speed
	if direction.length() > 0.0:
		var target_yaw := atan2(-direction.x, -direction.z)
		rotation.y = lerp_angle(rotation.y, target_yaw, clampf(turn_speed * delta, 0.0, 1.0))
	move_and_slide()


func _check_touch() -> void:
	if _has_caught or is_frozen or not active:
		return
	var player := _get_player()
	if player and not player.is_dead and _touch_area.overlaps_body(player):
		_has_caught = true
		caught_player.emit(player)
		player.die(self)


func _camera_sees(camera: Camera3D, point: Vector3, space: PhysicsDirectSpaceState3D, exclude: Array[RID]) -> bool:
	if camera == null or camera.is_position_behind(point) or not camera.is_position_in_frustum(point):
		return false
	var query := PhysicsRayQueryParameters3D.create(camera.global_position, point, sight_mask, exclude)
	return space.intersect_ray(query).is_empty()


func _get_player() -> Player:
	if _player == null or not is_instance_valid(_player):
		_player = get_tree().get_first_node_in_group("player") as Player
	return _player


func _next_pose() -> void:
	if _poses.size() < 2:
		return
	var next := randi() % (_poses.size() - 1)
	if next >= current_pose:
		next += 1 # Always a different pose.
	_show_pose(next)


func _show_pose(index: int) -> void:
	current_pose = index
	for i in _poses.size():
		_poses[i].visible = i == index


func _apply_tint() -> void:
	if not debug_tint:
		return
	for mesh in _mesh_root.find_children("*", "MeshInstance3D", true, false):
		mesh.material_override = _tint_frozen if is_frozen else _tint_free
