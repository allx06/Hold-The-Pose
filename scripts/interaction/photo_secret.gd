class_name PhotoSecret
extends Label3D
## Writing (or a detail) that only the camera sees (Phase 3.1 photo-only layer, layer 20). When a photo
## catches it (in frame, within `reveal_range`, nothing in between) it is revealed once: `revealed` fires,
## `reveal_flag` is set in GameState and Mai says `reveal_message`.

signal revealed

@export var reveal_flag: StringName = &""
@export var reveal_message := ""
@export var reveal_range := 8.0

var is_revealed := false


func _ready() -> void:
	add_to_group(&"photo_secret")
	layers = 1 << 19
	var gs := get_node_or_null(^"/root/GameState")
	if gs and reveal_flag != &"" and gs.has_flag(reveal_flag):
		is_revealed = true


## Called by PhotoCamera for each photo. Returns true if this photo revealed it.
func check_photo(camera: Camera3D, exclude: Array[RID]) -> bool:
	if is_revealed or camera == null:
		return false
	var p := global_position
	if camera.is_position_behind(p) or not camera.is_position_in_frustum(p):
		return false
	if camera.global_position.distance_to(p) > reveal_range:
		return false
	var query := PhysicsRayQueryParameters3D.create(camera.global_position, p, 4 | 16, exclude)
	var hit := get_world_3d().direct_space_state.intersect_ray(query)
	if not hit.is_empty() and hit.position.distance_to(p) > 0.25: # The wall it is written on is fine.
		return false
	is_revealed = true
	var gs := get_node_or_null(^"/root/GameState")
	if gs:
		if reveal_flag != &"":
			gs.set_flag(reveal_flag)
		if reveal_message != "":
			gs.say(reveal_message, 4.0)
	revealed.emit()
	return true
