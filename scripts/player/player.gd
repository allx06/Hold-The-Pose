class_name Player
extends CharacterBody3D
## First-person player: walk, jog with stamina, crouch, mouse look, quick 180 turn, head bob and an
## interact raycast. Statues call `take_touch()`: the first touch knocks Mai back and cracks the screen,
## a touch while still cracked restarts the room.
## Interactables are any physics object (body or area) with an `interact(player)` method.
## They may also have an `interact_prompt` String property, shown by the HUD.

## Emitted when the object under the crosshair changes. `prompt` is "" when nothing is targeted.
signal interact_target_changed(target: Node, prompt: String)
## Emitted on a touch that does not restart the room.
signal touched(by: Node3D)
## Emitted when a statue catches the player, before the death scare plays.
signal died(by: Node3D)

@export_group("Movement")
## Walk, jog and stamina come from the StatueTuning for the chosen difficulty when this is on.
@export var use_tuning := true
@export var walk_speed := 3.0
@export var jog_speed := 4.2
@export var crouch_speed := 1.5
@export var stamina_seconds := 4.0
@export var stamina_refill_seconds := 6.0
@export var acceleration := 12.0
@export var deceleration := 14.0

@export_group("Look")
@export var mouse_sensitivity := 0.0025
@export_range(10.0, 90.0) var max_look_angle := 85.0
@export var quick_turn_seconds := 0.35

@export_group("Crouch")
@export var stand_height := 1.7
@export var crouch_height := 1.0
@export var eye_offset := 0.12 ## Distance from the top of the capsule down to the eyes.
@export var crouch_transition_speed := 10.0

@export_group("Head bob")
@export var bob_enabled := true
@export var bob_frequency := 2.2
@export var bob_amplitude := 0.045

@export_group("Interact")
@export var interact_distance := 2.0

@export_group("Touch and death")
@export var knockback_distance := 3.0
@export var death_scare_seconds := 1.4 ## Scare length before the checkpoint reloads.
@export var reload_on_death := true ## Tests turn this off.

var is_crouching := false
var is_jogging := false
var is_turning := false
var is_dead := false
var stamina := 1.0 ## 0..1
var interact_target: Node = null

var _gravity: float = ProjectSettings.get_setting("physics/3d/default_gravity")
var _bob_time := 0.0
var _current_height := 1.7
var _knockback := Vector3.ZERO
var _stamina_locked := false # After running dry, wait for a quarter refill before jogging again.
var _crack: ColorRect
var _local_touches := 0 # Used only when the GameState autoload is not running.

@onready var _collision: CollisionShape3D = $CollisionShape3D
@onready var _capsule: CapsuleShape3D = _collision.shape
@onready var _head: Node3D = $Head
@onready var _camera: Camera3D = $Head/Camera3D
@onready var _interact_ray: RayCast3D = $Head/Camera3D/InteractRay
@onready var _ceiling_check: ShapeCast3D = $CeilingCheck
@onready var _flashlight: Flashlight = $Head/Camera3D/Flashlight


func _ready() -> void:
	if use_tuning:
		var t := StatueTuning.current(self)
		walk_speed = t.walk_speed
		jog_speed = t.jog_speed
		stamina_seconds = t.stamina_seconds
		stamina_refill_seconds = t.stamina_refill_seconds
		knockback_distance = t.knockback_distance
	_capsule = _capsule.duplicate() # So crouching never edits a shared resource.
	_collision.shape = _capsule
	_current_height = stand_height
	_apply_height(stand_height)
	_interact_ray.target_position = Vector3(0, 0, -interact_distance)
	_interact_ray.add_exception(self)
	_make_crack_overlay()
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func _unhandled_input(event: InputEvent) -> void:
	if is_dead:
		return
	if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		rotate_y(-event.relative.x * mouse_sensitivity)
		var limit := deg_to_rad(max_look_angle)
		_head.rotation.x = clampf(_head.rotation.x - event.relative.y * mouse_sensitivity, -limit, limit)
	elif event.is_action_pressed("pause") and get_tree().get_first_node_in_group(&"hud") == null:
		# Test levels without the HUD: Esc frees the mouse, a click captures it again.
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	elif event is InputEventMouseButton and event.pressed and Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	elif event.is_action_pressed("interact"):
		try_interact()
	elif event.is_action_pressed("quick_turn"):
		quick_turn()


func _physics_process(delta: float) -> void:
	if is_dead:
		velocity = Vector3.ZERO
		return
	_update_crouch(delta)
	_update_movement(delta)
	_update_head_bob(delta)
	_update_interact_target()


func _process(_delta: float) -> void:
	if _crack:
		_crack.visible = is_cracked()


func _update_movement(delta: float) -> void:
	if not is_on_floor():
		velocity.y -= _gravity * delta

	var input := Input.get_vector("move_left", "move_right", "move_forward", "move_back")
	var direction := (transform.basis * Vector3(input.x, 0, input.y)).normalized()
	var moving := direction != Vector3.ZERO

	# Jog: Shift while moving forward-ish, standing, with stamina left.
	var wants_jog := Input.is_action_pressed("jog") and moving and not is_crouching
	is_jogging = wants_jog and stamina > 0.0 and not _stamina_locked
	if is_jogging:
		stamina = maxf(stamina - delta / stamina_seconds, 0.0)
		if stamina <= 0.0:
			_stamina_locked = true
	else:
		stamina = minf(stamina + delta / stamina_refill_seconds, 1.0)
		if _stamina_locked and stamina >= 0.25:
			_stamina_locked = false

	var speed := crouch_speed if is_crouching else (jog_speed if is_jogging else walk_speed)
	var horizontal := Vector3(velocity.x, 0, velocity.z)
	var rate := acceleration if moving else deceleration
	horizontal = horizontal.move_toward(direction * speed, rate * delta)
	velocity.x = horizontal.x + _knockback.x
	velocity.z = horizontal.z + _knockback.z
	move_and_slide()
	velocity.x -= _knockback.x
	velocity.z -= _knockback.z
	_knockback = _knockback.move_toward(Vector3.ZERO, _knockback_decel() * delta)


func _update_crouch(delta: float) -> void:
	var wants_crouch := Input.is_action_pressed("crouch")
	if wants_crouch:
		is_crouching = true
	elif is_crouching and not _ceiling_check.is_colliding():
		is_crouching = false # Only stand up when there is room above.

	var target := crouch_height if is_crouching else stand_height
	if not is_equal_approx(_current_height, target):
		_current_height = move_toward(_current_height, target, crouch_transition_speed * delta)
		_apply_height(_current_height)


func _apply_height(height: float) -> void:
	_capsule.height = height
	_collision.position.y = height / 2.0
	_head.position.y = height - eye_offset
	_ceiling_check.position.y = height
	_ceiling_check.target_position = Vector3(0, maxf(stand_height - height, 0.01), 0)


func _update_head_bob(delta: float) -> void:
	var horizontal_speed := Vector2(velocity.x, velocity.z).length()
	if bob_enabled and is_on_floor() and horizontal_speed > 0.1:
		_bob_time += delta * horizontal_speed * bob_frequency
		var amplitude := bob_amplitude * (0.6 if is_crouching else 1.0)
		_camera.position.y = sin(_bob_time * TAU * 0.5) * amplitude
		_camera.position.x = cos(_bob_time * TAU * 0.25) * amplitude * 0.5
	else:
		_camera.position = _camera.position.lerp(Vector3.ZERO, 10.0 * delta)


func _update_interact_target() -> void:
	var target: Node = null
	if _interact_ray.is_colliding():
		var collider := _interact_ray.get_collider() as Node
		if collider and collider.has_method("interact"):
			target = collider
	if target != interact_target:
		interact_target = target
		var prompt := ""
		if target:
			var p = target.get("interact_prompt")
			prompt = p if p is String and p != "" else "Interact"
		interact_target_changed.emit(target, prompt)


## Calls `interact(self)` on the object under the crosshair. Returns true if there was one.
func try_interact() -> bool:
	if interact_target and is_instance_valid(interact_target):
		interact_target.interact(self)
		return true
	return false


## Spins the view 180 degrees in `quick_turn_seconds`, so checking behind is fast.
func quick_turn() -> void:
	if is_turning or is_dead:
		return
	is_turning = true
	var tween := create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	tween.tween_property(self, "rotation:y", rotation.y + PI, quick_turn_seconds)
	tween.finished.connect(func() -> void:
		rotation.y = wrapf(rotation.y, -PI, PI)
		is_turning = false)


func get_camera() -> Camera3D:
	return _camera


func get_flashlight() -> Flashlight:
	return _flashlight


func get_photo_camera() -> PhotoCamera:
	return get_node_or_null(^"Head/Camera3D/PhotoCamera") as PhotoCamera


## Called by a statue that reaches Mai. First touch: knockback, cracked screen, the statue is stunned.
## A touch while the screen is still cracked restarts the room.
func take_touch(by: Node3D) -> void:
	if is_dead:
		return
	var game_state := get_node_or_null(^"/root/GameState")
	var restart: bool
	if game_state:
		restart = game_state.register_touch()
	else:
		_local_touches += 1
		restart = _local_touches >= StatueTuning.current(self).touches_before_restart
	if restart:
		die(by)
		return
	if by:
		var away := global_position - by.global_position
		away.y = 0.0
		if away.length() < 0.01:
			away = transform.basis.z
		_knockback = away.normalized() * sqrt(2.0 * _knockback_decel() * knockback_distance)
	_hit_flash()
	touched.emit(by)


func is_cracked() -> bool:
	var game_state := get_node_or_null(^"/root/GameState")
	if game_state:
		return game_state.is_cracked()
	return _local_touches > 0


func _knockback_decel() -> float:
	return 20.0


## Plays the death scare, then reloads the checkpoint.
func die(by: Node3D = null) -> void:
	if is_dead:
		return
	is_dead = true
	velocity = Vector3.ZERO
	_knockback = Vector3.ZERO
	interact_target = null
	interact_target_changed.emit(null, "")
	died.emit(by)
	_play_death_scare(by)


func _make_crack_overlay() -> void:
	# Placeholder for the screen-crack art (Phase 2.4): a dark red vignette at the screen edges.
	var layer := CanvasLayer.new()
	layer.name = "CrackOverlay"
	layer.layer = 90
	add_child(layer)
	_crack = ColorRect.new()
	_crack.set_anchors_preset(Control.PRESET_FULL_RECT)
	_crack.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var mat := ShaderMaterial.new()
	var shader := Shader.new()
	shader.code = """shader_type canvas_item;
void fragment() {
	vec2 d = abs(UV - 0.5) * 2.0;
	float edge = smoothstep(0.55, 1.0, max(d.x, d.y));
	float cracks = step(0.92, fract(sin(dot(floor(UV * 40.0), vec2(12.9898, 78.233))) * 43758.5453));
	COLOR = vec4(0.45, 0.0, 0.0, edge * 0.75 + cracks * edge * 0.25);
}"""
	mat.shader = shader
	_crack.material = mat
	_crack.visible = false
	layer.add_child(_crack)


func _hit_flash() -> void:
	_sfx(&"hit")
	var shake := create_tween()
	for i in 6:
		shake.tween_property(_camera, "position", Vector3(randf_range(-0.04, 0.04), randf_range(-0.04, 0.04), 0), 0.03)
	shake.tween_property(_camera, "position", Vector3.ZERO, 0.05)


func _play_death_scare(by: Node3D) -> void:
	_sfx(&"sting")
	# Snap the view onto the statue's face.
	var tween := create_tween().set_parallel(true).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_OUT)
	if by:
		var face := by.global_position + Vector3(0, 1.65, 0)
		var to_face := face - _head.global_position
		var yaw := atan2(-to_face.x, -to_face.z)
		var pitch := atan2(to_face.y, Vector2(to_face.x, to_face.z).length())
		tween.tween_method(func(a: float) -> void: rotation.y = a, rotation.y,
			rotation.y + wrapf(yaw - rotation.y, -PI, PI), 0.12)
		tween.tween_property(_head, "rotation:x", pitch, 0.12)

	# Red flash, shake, then fade to black.
	var layer := CanvasLayer.new()
	layer.layer = 100
	layer.name = "DeathScare"
	add_child(layer)
	var overlay := ColorRect.new()
	overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	overlay.color = Color(0.6, 0.0, 0.0, 0.0)
	layer.add_child(overlay)
	var fx := create_tween()
	fx.tween_property(overlay, "color", Color(0.6, 0.0, 0.0, 0.55), 0.08)
	fx.tween_property(overlay, "color", Color(0.0, 0.0, 0.0, 1.0), death_scare_seconds * 0.6).set_delay(0.25)
	_hit_flash()

	if reload_on_death:
		await get_tree().create_timer(death_scare_seconds).timeout
		# Looked up at runtime so the script also compiles in tools and tests that run before autoloads.
		var game_state := get_node_or_null(^"/root/GameState")
		if game_state:
			game_state.respawn()
		else:
			get_tree().reload_current_scene()


func _sfx(sound: StringName) -> void:
	var audio := get_node_or_null(^"/root/AudioManager")
	if audio:
		audio.play_sfx(PlaceholderSfx.get_sound(sound))
