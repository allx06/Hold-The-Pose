class_name SafeThreshold
extends Area3D
## A doorway, with a BoxShape3D covering it. Statues refuse any stalk step that would land inside it when
##   - it is `safe` and lit: a doorway with a hallway lamp (`lamp_path`, or always if no lamp is set),
##     which no statue crosses, or
##   - the statue is taller than `height`: tall figures (2.6 m) do not fit through normal doorways (2.4 m).

@export var enabled := true
## Lit doorways are safe for Mai. Turn off for a plain doorway that only stops tall figures.
@export var safe := true
@export var lamp_path: NodePath
@export var height := 2.4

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


## True while this doorway keeps every statue out (safe, enabled and its lamp on).
func is_active() -> bool:
	if not enabled or not safe or _box == null:
		return false
	if lamp_path.is_empty():
		return true
	var lamp := get_node_or_null(lamp_path) as Node3D
	return lamp != null and lamp.is_visible_in_tree()


## True if `point` (world space) is inside the doorway box while it is active (ignores height).
func contains_point(point: Vector3) -> bool:
	return is_active() and _inside(point)


## True if a straight move from `a` to `b` by a statue of `statue_height` would enter the doorway box.
func blocks_move(a: Vector3, b: Vector3, statue_height: float = 0.0) -> bool:
	if not enabled or _box == null:
		return false
	if not (is_active() or statue_height > height):
		return false
	for i in 5:
		if _inside(a.lerp(b, (i + 1) / 5.0)):
			return true
	return false


func _inside(point: Vector3) -> bool:
	var local := _shape_node.global_transform.affine_inverse() * point
	var half := _box.size / 2.0
	return absf(local.x) <= half.x and absf(local.z) <= half.z
