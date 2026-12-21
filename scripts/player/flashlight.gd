class_name Flashlight
extends SpotLight3D
## Player flashlight. Toggled with the "flashlight" action. No battery.
## Flickers when a statue is within the tuning's flicker distance (4 m on Normal), and on demand
## through `flicker_burst()` for scripted story moments. It never flickers at random otherwise.
## `illuminates(point)` is the gameplay test used by statues to decide if they are lit.

signal toggled_on_off(is_on: bool)

@export var start_on := true
@export var flicker_strength := 0.85 ## How dark the dips get (0 = none, 1 = fully off).
## Layers that block the beam: world (3) and light_blocker (5).
@export_flags_3d_physics var blocking_mask := 4 | 16

var is_on := false
## A dead flashlight stays off until revived (the basement, Phase 4.5).
var is_dead := false

var _base_energy := 1.0
var _flicker_distance := 4.0
var _burst_left := 0.0
var _dip_timer := 0.0


func _ready() -> void:
	_base_energy = light_energy
	_flicker_distance = StatueTuning.current(self).flicker_distance
	set_on(start_on)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("flashlight"):
		toggle()


func toggle() -> void:
	set_on(not is_on)


func set_on(value: bool) -> void:
	if is_dead:
		value = false
	if value == is_on and visible == value:
		return
	is_on = value
	visible = value
	toggled_on_off.emit(is_on)


## Kills the flashlight (off, and F does nothing) or brings it back on.
func set_dead(dead: bool) -> void:
	if dead == is_dead:
		return
	is_dead = dead
	if dead:
		flicker_burst(0.6)
		set_on(false)
	else:
		set_on(true)


## Flickers hard for `seconds` (scripted story moments).
func flicker_burst(seconds: float = 1.5) -> void:
	_burst_left = seconds


func _process(delta: float) -> void:
	var amount := 0.0
	var nearest := get_nearest_statue_distance()
	if nearest < _flicker_distance:
		amount = 1.0 - nearest / _flicker_distance
	if _burst_left > 0.0:
		_burst_left -= delta
		amount = 1.0

	if _dip_timer > 0.0:
		_dip_timer -= delta
		return
	if amount > 0.0 and randf() < amount * 12.0 * delta:
		# A short dip; closer statues give more frequent, deeper and longer dips.
		_dip_timer = randf_range(0.03, 0.08 + 0.15 * amount)
		light_energy = _base_energy * (1.0 - flicker_strength * randf_range(0.5, 1.0) * maxf(amount, 0.4))
	else:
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
