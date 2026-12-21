class_name SafeThreshold
extends Area3D
## A lit doorway that statues will not cross. Put one in each doorway that has a hallway lamp, with a
## BoxShape3D covering the doorway. It only works while its lamp is on (`lamp_path`), or always if
## no lamp is set. Statues refuse any stalk step that would land inside the box.

@export var enabled := true
@export var lamp_path: NodePath

var _box: BoxShape3D
var _shape_node: CollisionShape3D


func _ready() -> void:
	add_to_group("safe_threshold")
	collision_layer = 0
	collision_mask = 0
	monitoring = false
	monitorable = false
	for child in get_children():
		if child is CollisionShape3D and child.shape is BoxShape3D:
			_shape_node = child
			_box = child.shape
			break


func is_active() -> bool:
	if not enabled or _box == null:
		return false
	if lamp_path.is_empty():
		return true
	var lamp := get_node_or_null(lamp_path) as Node3D
	return lamp != null and lamp.is_visible_in_tree()


## True if `point` (world space) is inside the doorway box, ignoring height.
func contains_point(point: Vector3) -> bool:
	if not is_active():
		return false
	var local := _shape_node.global_transform.affine_inverse() * point
	var half := _box.size / 2.0
	return absf(local.x) <= half.x and absf(local.z) <= half.z


## True if a straight move from `a` to `b` would enter the doorway box.
func blocks_move(a: Vector3, b: Vector3) -> bool:
	if not is_active():
		return false
	for i in 5:
		if contains_point(a.lerp(b, (i + 1) / 5.0)):
			return true
	return false
