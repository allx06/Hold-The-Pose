class_name Statue
extends CharacterBody3D
## A plaster statue. It is frozen only while the player both SEES it and it is LIT.
##   Seen: at least one sight point is inside the camera view with nothing blocking the line from the camera.
##   Lit:  that same point is in the flashlight beam, or the statue stands in an enabled LightZone.
## Movement toward the player comes in Phase 1.4; this script only decides `is_frozen`.

signal frozen_changed(frozen: bool)

## Layers that block the player's view: statue (2), world (3) and light_blocker (5).
@export_flags_3d_physics var sight_mask := 2 | 4 | 16
## Tint the statue blue when frozen and red when free to move (for test levels).
@export var debug_tint := false

var is_seen := false
var is_lit := false
var is_frozen := false

var _player: Player
var _sight_points: Array[Node3D] = []
var _tint_frozen: StandardMaterial3D
var _tint_free: StandardMaterial3D

@onready var _mesh_root: Node3D = $Mesh


func _ready() -> void:
	add_to_group("statue")
	for child in $SightPoints.get_children():
		if child is Node3D:
			_sight_points.append(child)
	if debug_tint:
		_tint_frozen = StandardMaterial3D.new()
		_tint_frozen.albedo_color = Color(0.55, 0.7, 1.0)
		_tint_free = StandardMaterial3D.new()
		_tint_free.albedo_color = Color(1.0, 0.45, 0.4)
		_apply_tint()


func _physics_process(_delta: float) -> void:
	update_visibility()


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
			if zone_lit or point_lit:
				frozen = true
				break

	is_seen = seen
	is_lit = zone_lit or lit_by_flashlight
	if frozen != is_frozen:
		is_frozen = frozen
		_apply_tint()
		frozen_changed.emit(is_frozen)


func is_in_light_zone() -> bool:
	for zone in get_tree().get_nodes_in_group("light_zone"):
		if zone is LightZone and zone.lights_body(self):
			return true
	return false


func _camera_sees(camera: Camera3D, point: Vector3, space: PhysicsDirectSpaceState3D, exclude: Array[RID]) -> bool:
	if camera == null or camera.is_position_behind(point) or not camera.is_position_in_frustum(point):
		return false
	var query := PhysicsRayQueryParameters3D.create(camera.global_position, point, sight_mask, exclude)
	return space.intersect_ray(query).is_empty()


func _get_player() -> Player:
	if _player == null or not is_instance_valid(_player):
		_player = get_tree().get_first_node_in_group("player") as Player
	return _player


func _apply_tint() -> void:
	if not debug_tint:
		return
	for child in _mesh_root.get_children():
		if child is MeshInstance3D:
			child.material_override = _tint_frozen if is_frozen else _tint_free
