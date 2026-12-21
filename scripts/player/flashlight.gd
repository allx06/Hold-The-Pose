class_name Flashlight
extends SpotLight3D
## Player flashlight. Toggled with the "flashlight" action.
## Flickers as the nearest statue gets closer (and when the battery is low).
## `illuminates(point)` is the gameplay test used by statues to decide if they are lit.

signal toggled_on_off(is_on: bool)
signal battery_changed(charge: float) ## 0.0 to 1.0

@export var start_on := true

@export_group("Battery")
## Off by default; the plan says to decide in playtesting.
@export var use_battery := false
@export var battery_seconds := 120.0 ## Full charge lasts this long while on.
@export var recharge_seconds := 60.0 ## Empty to full while off. 0 = never recharges.
@export_range(0.0, 1.0) var min_charge_to_turn_on := 0.1
@export_range(0.0, 1.0) var low_battery_flicker := 0.15 ## Starts flickering below this charge.

@export_group("Flicker")
@export var flicker_distance := 8.0 ## Statues closer than this make the light flicker.
@export var flicker_strength := 0.85 ## How dark the dips get (0 = none, 1 = fully off).

@export_group("Light check")
## Layers that block the beam: world (3) and light_blocker (5).
@export_flags_3d_physics var blocking_mask := 4 | 16

var is_on := false
var charge := 1.0

var _base_energy := 1.0
var _flicker_amount := 0.0 # 0..1, how strongly to flicker this frame.
var _dip_timer := 0.0


func _ready() -> void:
	_base_energy = light_energy
	set_on(start_on)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("flashlight"):
		toggle()


func toggle() -> void:
	set_on(not is_on)


func set_on(value: bool) -> void:
	if value and use_battery and charge < min_charge_to_turn_on:
		value = false
	if value == is_on and visible == value:
		return
	is_on = value
	visible = value
	toggled_on_off.emit(is_on)


func _process(delta: float) -> void:
	_update_battery(delta)
	_update_flicker(delta)


func _update_battery(delta: float) -> void:
	if not use_battery:
		return
	var old := charge
	if is_on:
		charge = maxf(charge - delta / battery_seconds, 0.0)
		if charge <= 0.0:
			set_on(false)
	elif recharge_seconds > 0.0:
		charge = minf(charge + delta / recharge_seconds, 1.0)
	if not is_equal_approx(old, charge):
		battery_changed.emit(charge)


func _update_flicker(delta: float) -> void:
	_flicker_amount = 0.0
	var nearest := get_nearest_statue_distance()
	if nearest < flicker_distance:
		_flicker_amount = 1.0 - nearest / flicker_distance
	if use_battery and charge < low_battery_flicker:
		_flicker_amount = maxf(_flicker_amount, 1.0 - charge / low_battery_flicker)

	if _dip_timer > 0.0:
		_dip_timer -= delta
	elif _flicker_amount > 0.0 and randf() < _flicker_amount * 12.0 * delta:
		# Start a short dip; closer statues give more frequent, deeper and longer dips.
		_dip_timer = randf_range(0.03, 0.08 + 0.15 * _flicker_amount)
		light_energy = _base_energy * (1.0 - flicker_strength * randf_range(0.5, 1.0) * maxf(_flicker_amount, 0.4))
		return
	if _dip_timer <= 0.0:
		light_energy = move_toward(light_energy, _base_energy, 12.0 * delta)


## Distance to the closest node in the "statue" group, or INF if none.
func get_nearest_statue_distance() -> float:
	var best := INF
	for statue in get_tree().get_nodes_in_group("statue"):
		if statue is Node3D:
			best = minf(best, global_position.distance_to(statue.global_position))
	return best


## True if the flashlight is on and `point` is inside the beam cone and range with nothing in the way.
## Flicker is visual only and never counts as "off".
func illuminates(point: Vector3, exclude: Array[RID] = []) -> bool:
	if not is_on or not is_inside_tree():
		return false
	var to_point := point - global_position
	var distance := to_point.length()
	if distance > spot_range or distance < 0.001:
		return false
	var forward := -global_transform.basis.z.normalized()
	if rad_to_deg(forward.angle_to(to_point / distance)) > spot_angle:
		return false
	var query := PhysicsRayQueryParameters3D.create(global_position, point, blocking_mask, exclude)
	return get_world_3d().direct_space_state.intersect_ray(query).is_empty()
