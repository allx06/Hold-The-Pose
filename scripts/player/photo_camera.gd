class_name PhotoCamera
extends Node3D
## Mai's camera (Phase 3.1). Right mouse ("camera") takes a flash photo:
##   - every awake statue with a sight point in the frame (and nothing in between, within the tuning's
##     flash_range) is locked for flash_lock seconds (6 s), lit or not, so it works in total darkness;
##   - the photo preview also shows things on the photo-only render layer (20), such as hidden chalk
##     writing, which the normal view never shows.
## Shots come from GameState (3 per room on Normal), refilled at hallway lamps (RoomCheckpoint).
## Child of the player's Camera3D.

## Emitted right away with the statues the flash locked.
signal photo_taken(locked: Array)
## Emitted once the preview image has been drawn (not in headless runs).
signal photo_developed(photo: Texture2D)
signal out_of_film

const PHOTO_ONLY_LAYER := 20 ## Visual layer for things only photos show (set it on the node's layers).

@export var cooldown := 0.8
@export var preview_size := Vector2i(320, 240)

var last_photo: Texture2D
var local_shots := 3 ## Used only when the GameState autoload is not running.

var _cooldown_left := 0.0
var _flash: OmniLight3D
var _viewport: SubViewport
var _photo_cam: Camera3D


func _ready() -> void:
	var cam := _camera()
	if cam:
		cam.set_cull_mask_value(PHOTO_ONLY_LAYER, false)
	_flash = OmniLight3D.new()
	_flash.name = "Flash"
	_flash.light_energy = 0.0
	_flash.omni_range = 16.0
	_flash.light_color = Color(0.95, 0.97, 1.0)
	_flash.visible = false
	add_child(_flash)
	_viewport = SubViewport.new()
	_viewport.name = "PhotoViewport"
	_viewport.size = preview_size
	_viewport.render_target_update_mode = SubViewport.UPDATE_DISABLED
	add_child(_viewport)
	_photo_cam = Camera3D.new()
	_photo_cam.cull_mask = 0xFFFFF # Every layer, photo-only included.
	_viewport.add_child(_photo_cam)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("camera"):
		take_photo()


func _process(delta: float) -> void:
	_cooldown_left = maxf(_cooldown_left - delta, 0.0)


func shots_left() -> int:
	var gs := get_node_or_null(^"/root/GameState")
	return gs.shots_left if gs else local_shots


## Takes a photo if there is film. Returns true when a photo was taken.
func take_photo() -> bool:
	var player := owner as Player
	if _cooldown_left > 0.0 or (player and player.is_dead):
		return false
	var gs := get_node_or_null(^"/root/GameState")
	if gs:
		if not gs.use_shot():
			gs.say("Out of film. The hallway lamps refill the camera.", 2.5)
			out_of_film.emit()
			return false
	elif local_shots > 0:
		local_shots -= 1
	else:
		out_of_film.emit()
		return false
	_cooldown_left = cooldown
	var locked := lock_statues_in_frame()
	_flash_burst()
	_check_secrets()
	photo_taken.emit(locked)
	_capture()
	return true


## Locks every awake statue the camera frame catches. Returns the statues it locked.
func lock_statues_in_frame() -> Array:
	var cam := _camera()
	var locked := []
	if cam == null:
		return locked
	var t := StatueTuning.current(self)
	var space := get_world_3d().direct_space_state
	var player := owner as CollisionObject3D
	for statue in get_tree().get_nodes_in_group(&"statue"):
		if not (statue is Statue) or not statue.is_awake():
			continue
		var exclude: Array[RID] = [statue.get_rid()]
		if player:
			exclude.append(player.get_rid())
		for point in statue.get_sight_points():
			if cam.is_position_behind(point) or not cam.is_position_in_frustum(point):
				continue
			if cam.global_position.distance_to(point) > t.flash_range:
				continue
			var query := PhysicsRayQueryParameters3D.create(cam.global_position, point, statue.sight_mask, exclude)
			if space.intersect_ray(query).is_empty():
				statue.flash_lock(t.flash_lock)
				locked.append(statue)
				break
	return locked


## Lets photo-only writing in the frame know it was photographed.
func _check_secrets() -> void:
	var cam := _camera()
	var exclude: Array[RID] = []
	if owner is CollisionObject3D:
		exclude.append((owner as CollisionObject3D).get_rid())
	for secret in get_tree().get_nodes_in_group(&"photo_secret"):
		if secret.has_method(&"check_photo"):
			secret.check_photo(cam, exclude)


func _flash_burst() -> void:
	var audio := get_node_or_null(^"/root/AudioManager")
	if audio:
		audio.play_sfx(PlaceholderSfx.get_sound(&"shutter"))
	_flash.visible = true
	_flash.light_energy = 6.0
	var tween := create_tween()
	tween.tween_property(_flash, "light_energy", 0.0, 0.25).set_delay(0.06)
	tween.tween_callback(func() -> void: _flash.visible = false)


func _capture() -> void:
	var cam := _camera()
	if cam:
		_photo_cam.global_transform = cam.global_transform
		_photo_cam.fov = cam.fov
	_viewport.render_target_update_mode = SubViewport.UPDATE_ONCE
	await RenderingServer.frame_post_draw
	var image := _viewport.get_texture().get_image()
	if image and not image.is_empty():
		last_photo = ImageTexture.create_from_image(image)
		photo_developed.emit(last_photo)


func _camera() -> Camera3D:
	return get_parent() as Camera3D
