class_name Mirror
extends StaticBody3D
## A rotatable mirror on a stand (Phase 3.3). E turns it by `turn_step` degrees.
## Mirrors count as seeing a mirror-bound statue when either:
##   - the mirror is aimed at it (`pins`): a sight point is within `view_angle` of the mirror's facing and
##     `view_range`, with nothing in between. Arrange mirrors to keep it pinned while you work.
##   - Mai looks at it through the mirror (`player_sees_reflection`): the ray from her camera to the mirror,
##     reflected off it, reaches the statue.
## The mirror faces its local -Z. The reflective face is a placeholder material until Phase 6.

signal turned(yaw_degrees: float)

@export var interact_prompt := "Turn the mirror"
@export var turn_step := 45.0
@export var view_angle := 35.0
@export var view_range := 10.0
@export_flags_3d_physics var sight_mask := 4 | 16
@export var surface_height := 1.3 ## Height of the mirror's centre above its origin.

var _turning := false


func _ready() -> void:
	add_to_group(&"mirror")


func interact(_player: Node) -> void:
	turn()


func turn() -> void:
	if _turning:
		return
	var audio := get_node_or_null(^"/root/AudioManager")
	if audio:
		audio.play_sfx(PlaceholderSfx.get_sound(&"drawer"), -8.0, 1.4)
	_turning = true
	var tween := create_tween().set_trans(Tween.TRANS_SINE)
	tween.tween_property(self, "rotation:y", rotation.y + deg_to_rad(turn_step), 0.3)
	tween.finished.connect(func() -> void:
		_turning = false
		turned.emit(rad_to_deg(rotation.y)))


func get_surface_center() -> Vector3:
	return global_transform * Vector3(0, surface_height, 0)


func get_normal() -> Vector3:
	return -global_transform.basis.z.normalized()


## True if the mirror is aimed at `point` with a clear view.
func pins(point: Vector3, exclude: Array[RID] = []) -> bool:
	var center := get_surface_center()
	var to := point - center
	var dist := to.length()
	if dist > view_range or dist < 0.01:
		return false
	if rad_to_deg(get_normal().angle_to(to / dist)) > view_angle:
		return false
	return _clear(center, point, exclude)


## True if `camera` sees `point` reflected in this mirror.
func player_sees_reflection(camera: Camera3D, point: Vector3, exclude: Array[RID] = []) -> bool:
	if camera == null:
		return false
	var center := get_surface_center()
	var normal := get_normal()
	var incoming := center - camera.global_position
	if incoming.dot(normal) >= 0.0: # Camera is behind the mirror.
		return false
	if camera.is_position_behind(center) or not camera.is_position_in_frustum(center):
		return false
	if not _clear(camera.global_position, center, exclude):
		return false
	var reflected := incoming.bounce(normal).normalized()
	var to := point - center
	if to.length() > view_range or rad_to_deg(reflected.angle_to(to.normalized())) > 25.0:
		return false
	return _clear(center, point, exclude)


func _clear(from: Vector3, to: Vector3, exclude: Array[RID]) -> bool:
	var ex := exclude.duplicate()
	ex.append(get_rid())
	var query := PhysicsRayQueryParameters3D.create(from, to, sight_mask, ex)
	return get_world_3d().direct_space_state.intersect_ray(query).is_empty()
