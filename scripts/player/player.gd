class_name Player
extends CharacterBody3D
## First-person player: walk, crouch, mouse look, head bob and an interact raycast.
## Interactables are any physics object (body or area) with an `interact(player)` method.
## They may also have an `interact_prompt` String property, shown by the HUD.

## Emitted when the object under the crosshair changes. `prompt` is "" when nothing is targeted.
signal interact_target_changed(target: Node, prompt: String)

@export_group("Movement")
@export var walk_speed := 3.0
@export var crouch_speed := 1.5
@export var acceleration := 12.0
@export var deceleration := 14.0

@export_group("Look")
@export var mouse_sensitivity := 0.0025
@export_range(10.0, 90.0) var max_look_angle := 85.0

@export_group("Crouch")
@export var stand_height := 1.7
@export var crouch_height := 1.0
@export var eye_offset := 0.12 ## Distance from the top of the capsule down to the eyes.
@export var crouch_transition_speed := 10.0

@export_group("Head bob")
@export var bob_enabled := true
@export var bob_frequency := 2.2 ## Steps per metre walked, roughly.
@export var bob_amplitude := 0.045

@export_group("Interact")
@export var interact_distance := 2.0

var is_crouching := false
var interact_target: Node = null

var _gravity: float = ProjectSettings.get_setting("physics/3d/default_gravity")
var _bob_time := 0.0
var _current_height := 1.7

@onready var _collision: CollisionShape3D = $CollisionShape3D
@onready var _capsule: CapsuleShape3D = _collision.shape
@onready var _head: Node3D = $Head
@onready var _camera: Camera3D = $Head/Camera3D
@onready var _interact_ray: RayCast3D = $Head/Camera3D/InteractRay
@onready var _ceiling_check: ShapeCast3D = $CeilingCheck
@onready var _flashlight: Flashlight = $Head/Camera3D/Flashlight


func _ready() -> void:
	_capsule = _capsule.duplicate() # So crouching never edits a shared resource.
	_collision.shape = _capsule
	_current_height = stand_height
	_apply_height(stand_height)
	_interact_ray.target_position = Vector3(0, 0, -interact_distance)
	_interact_ray.add_exception(self)
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		rotate_y(-event.relative.x * mouse_sensitivity)
		var limit := deg_to_rad(max_look_angle)
		_head.rotation.x = clampf(_head.rotation.x - event.relative.y * mouse_sensitivity, -limit, limit)
	elif event.is_action_pressed("pause"):
		# Temporary until the pause menu (Phase 2.4): Esc frees the mouse, a click captures it again.
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	elif event is InputEventMouseButton and event.pressed and Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	elif event.is_action_pressed("interact"):
		try_interact()


func _physics_process(delta: float) -> void:
	_update_crouch(delta)
	_update_movement(delta)
	_update_head_bob(delta)
	_update_interact_target()


func _update_movement(delta: float) -> void:
	if not is_on_floor():
		velocity.y -= _gravity * delta

	var input := Input.get_vector("move_left", "move_right", "move_forward", "move_back")
	var direction := (transform.basis * Vector3(input.x, 0, input.y)).normalized()
	var speed := crouch_speed if is_crouching else walk_speed
	var horizontal := Vector3(velocity.x, 0, velocity.z)
	var rate := acceleration if direction != Vector3.ZERO else deceleration
	horizontal = horizontal.move_toward(direction * speed, rate * delta)
	velocity.x = horizontal.x
	velocity.z = horizontal.z
	move_and_slide()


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
	# Check the space between the crouched top and the standing top.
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


func get_camera() -> Camera3D:
	return _camera


func get_flashlight() -> Flashlight:
	return _flashlight
