class_name FusePickup
extends StaticBody3D
## A fuse lying somewhere dark (Phase 4.5). It shows only in camera photos (its mesh sits on the photo-only
## layer 20) until a photo catches it. Then it glints in the normal view and Mai can pick it up with E,
## which sets `fuse_flag` in GameState.

signal revealed
signal picked_up

@export var fuse_flag: StringName = &"fuse"
@export var interact_prompt := "Take the fuse"
@export var reveal_range := 10.0

var is_revealed := false


func _ready() -> void:
	add_to_group(&"photo_secret")
	var gs := get_node_or_null(^"/root/GameState")
	if gs and gs.has_flag(fuse_flag):
		queue_free()
		return
	_set_revealed(false)


## Called by PhotoCamera for each photo. Returns true if this photo revealed it.
func check_photo(camera: Camera3D, exclude: Array[RID]) -> bool:
	if is_revealed or camera == null:
		return false
	var p := global_position
	if camera.is_position_behind(p) or not camera.is_position_in_frustum(p):
		return false
	if camera.global_position.distance_to(p) > reveal_range:
		return false
	var ex := exclude.duplicate()
	ex.append(get_rid())
	var query := PhysicsRayQueryParameters3D.create(camera.global_position, p, 4 | 16, ex)
	if not get_world_3d().direct_space_state.intersect_ray(query).is_empty():
		return false
	_set_revealed(true)
	var gs := get_node_or_null(^"/root/GameState")
	if gs:
		gs.say("Something glints in the photo: a fuse.", 2.5)
	revealed.emit()
	return true


func interact(_player: Node) -> void:
	if not is_revealed:
		return
	var gs := get_node_or_null(^"/root/GameState")
	if gs:
		gs.set_flag(fuse_flag)
		gs.say("You pocket the fuse.", 2.0)
	picked_up.emit()
	queue_free()


func _set_revealed(value: bool) -> void:
	is_revealed = value
	collision_layer = 8 if value else 0
	for child in get_children():
		if child is VisualInstance3D:
			child.layers = 1 if value else 1 << 19
