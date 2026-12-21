class_name Statue
extends CharacterBody3D
## A plaster statue, following the game design document rules:
##   Seen    = one of its sight points (head, chest, feet) is in the central part of the screen, a ray from
##             the camera reaches it (other statues never block that ray), and the point is lit by the
##             flashlight or a room lamp.
##   Dormant = asleep. Wakes from `wake()` (clue pickups, scripted moments) or Mai jogging nearby.
##   Hunting = awake and free. While unseen it stalks toward Mai in jumps, a new pose each jump.
##   Locked  = seen for `glance_needed` seconds, then holds still for `glance_lock` seconds even when
##             unseen. Looking again refreshes it. Dust and a creak warn in the last part.
##   Stunned = just touched Mai; holds still for `stun_time` seconds.
## All numbers come from a StatueTuning resource (the chosen difficulty unless `tuning` is set).

signal state_changed(state: State)
signal stepped ## One stalk step (play the scrape here).
signal lock_warning ## The lock is about to run out (dust and creak).
signal touched_player(player: Player)

enum State { DORMANT, HUNTING, LOCKED, STUNNED }

## Leave empty to use the difficulty chosen in GameState.
@export var tuning: StatueTuning
## Statues with the same room id share the hunter cap.
@export var room_id: StringName = &""
@export var start_awake := false
## Bust mode (tutorial bust): only turns to face Mai while unseen; never moves or touches.
@export var stationary := false
## true = seen only counts when lit (design rule). false = seen even in the dark.
@export var require_light := true
## Layers that block the player's view: world (3) and light_blocker (5). Never the statue layer.
@export_flags_3d_physics var sight_mask := 4 | 16
@export var show_debug_label := true

## Per-room hunter caps set by level scripts (room_id -> cap). The tuning's max_hunters is the upper limit.
static var room_caps: Dictionary = {}

var state: State = State.DORMANT
var is_seen := false ## Seen this frame (in view, unblocked and lit).
var is_visible_to_player := false ## In view and unblocked, lit or not.
var is_lit := false
var current_pose := 0
var wake_pending := false

var _t: StatueTuning
var _player: Player
var _sight_points: Array[Node3D] = []
var _poses: Array[Node3D] = []
var _seen_time := 0.0
var _lock_left := 0.0
var _stun_left := 0.0
var _step_timer := 0.0
var _warned := false

@onready var _agent: NavigationAgent3D = $NavigationAgent3D
@onready var _label: Label3D = $DebugLabel
@onready var _dust: CPUParticles3D = $Dust


func _ready() -> void:
	add_to_group("statue")
	_t = tuning if tuning else StatueTuning.current(self)
	for child in $SightPoints.get_children():
		if child is Node3D:
			_sight_points.append(child)
	for child in $Mesh/Poses.get_children():
		if child is Node3D:
			_poses.append(child)
	_show_pose(0)
	_dust.emitting = false
	_label.visible = show_debug_label and OS.is_debug_build()
	if start_awake:
		wake.call_deferred()


func _physics_process(delta: float) -> void:
	update_visibility()
	_seen_time = _seen_time + delta if is_seen else 0.0
	var glanced := _seen_time >= _t.glance_needed

	match state:
		State.DORMANT:
			if wake_pending or _player_jogging_near():
				wake()
		State.HUNTING:
			if glanced:
				_lock()
			elif not is_seen:
				_step_timer -= delta
				if _step_timer <= 0.0:
					_step_timer = _t.stalk_step_interval
					_take_step()
				if not stationary:
					_check_touch()
		State.LOCKED:
			if glanced:
				_lock() # Looking again refreshes the lock.
			_lock_left -= delta
			if _lock_left <= _t.lock_warning and not _warned:
				_warned = true
				_dust.emitting = true
				lock_warning.emit()
			if _lock_left <= 0.0:
				_set_state(State.HUNTING)
				_next_pose()
		State.STUNNED:
			_stun_left -= delta
			if _stun_left <= 0.0:
				_set_state(State.HUNTING)
	_update_label()


## Wakes the statue. If the room already has `max_hunters` awake statues it waits, and wakes as soon
## as a slot frees up.
func wake() -> void:
	if state != State.DORMANT:
		return
	wake_pending = true
	if _awake_in_room() < get_hunter_cap():
		wake_pending = false
		_step_timer = _t.stalk_step_interval
		_set_state(State.HUNTING)


## How many statues with this room_id may hunt at once.
func get_hunter_cap() -> int:
	return mini(room_caps.get(room_id, _t.max_hunters), _t.max_hunters)


static func set_room_cap(room: StringName, cap: int) -> void:
	room_caps[room] = cap


func is_awake() -> bool:
	return state != State.DORMANT


func is_locked() -> bool:
	return state == State.LOCKED


## Seconds of lock left (0 when not locked).
func get_lock_left() -> float:
	return _lock_left if state == State.LOCKED else 0.0


func stun() -> void:
	_stun_left = _t.stun_time
	_set_state(State.STUNNED)


func get_tuning() -> StatueTuning:
	return _t


## Recomputes is_seen / is_visible_to_player / is_lit. Called every physics frame.
func update_visibility() -> void:
	var seen := false
	var visible_any := false
	var lit_any := false
	var player := _get_player()
	var zone_lit := is_in_light_zone()
	if player:
		var camera := player.get_camera()
		var flashlight := player.get_flashlight()
		var exclude: Array[RID] = [get_rid(), player.get_rid()]
		var space := get_world_3d().direct_space_state
		for point_node in _sight_points:
			var point := point_node.global_position
			var point_lit := zone_lit or (flashlight != null and flashlight.illuminates(point, exclude))
			lit_any = lit_any or point_lit
			if not _camera_sees(camera, point, space, exclude):
				continue
			visible_any = true
			if point_lit or not require_light:
				seen = true
	is_seen = seen
	is_visible_to_player = visible_any
	is_lit = lit_any


func is_in_light_zone() -> bool:
	for zone in get_tree().get_nodes_in_group("light_zone"):
		if zone is LightZone and zone.lights_body(self):
			return true
	return false


func _lock() -> void:
	_lock_left = _t.glance_lock
	_warned = false
	_dust.emitting = false
	if state != State.LOCKED:
		_set_state(State.LOCKED)


func _take_step() -> void:
	var player := _get_player()
	if player == null or player.is_dead:
		return
	if stationary:
		_turn_step(player)
		return
	var to_player := player.global_position - global_position
	to_player.y = 0.0
	var distance := to_player.length()
	var speed := _t.catch_up_speed if distance > _t.catch_up_distance else _t.unseen_speed
	var step_length := speed * _t.stalk_step_interval

	_agent.target_position = player.global_position
	var next := _agent.get_next_path_position()
	var direction := next - global_position
	direction.y = 0.0
	if direction.length() < 0.05 or _agent.is_navigation_finished():
		direction = to_player # No path yet, or already at the end: head straight for Mai.
	direction = direction.normalized()
	# Do not jump past Mai: stop where the touch would happen.
	step_length = minf(step_length, maxf(distance - _t.touch_distance * 0.8, 0.0))
	if step_length <= 0.01:
		return
	var dest := global_position + direction * step_length

	# Keep apart from other statues.
	for other in get_tree().get_nodes_in_group("statue"):
		if other == self or not (other is Node3D):
			continue
		var away: Vector3 = dest - other.global_position
		away.y = 0.0
		if away.length() < _t.spacing:
			if away.length() < 0.01:
				away = direction.cross(Vector3.UP)
			dest = other.global_position + away.normalized() * _t.spacing
			dest.y = global_position.y
	if (dest - global_position).length() > step_length * 1.5:
		return # Spacing pushed the step too far; wait for the next one.

	# Never cross a lit doorway.
	for threshold in get_tree().get_nodes_in_group("safe_threshold"):
		if threshold is SafeThreshold and threshold.blocks_move(global_position, dest):
			return

	var motion := dest - global_position
	motion.y = 0.0
	velocity = motion * Engine.physics_ticks_per_second
	move_and_slide()
	velocity = Vector3.ZERO
	var face := player.global_position - global_position
	rotation.y = atan2(-face.x, -face.z)
	_next_pose()
	stepped.emit()
	var scrape := get_node_or_null(^"Scrape") as AudioStreamPlayer3D
	if scrape and scrape.stream:
		scrape.play()


## Bust mode: turn up to 60 degrees toward Mai per step.
func _turn_step(player: Player) -> void:
	var face := player.global_position - global_position
	var target_yaw := atan2(-face.x, -face.z)
	var diff := wrapf(target_yaw - rotation.y, -PI, PI)
	if absf(diff) < 0.05:
		return
	rotation.y += clampf(diff, -PI / 3.0, PI / 3.0)
	stepped.emit()


func _check_touch() -> void:
	var player := _get_player()
	if player == null or player.is_dead:
		return
	var d := player.global_position - global_position
	d.y = 0.0
	if d.length() <= _t.touch_distance:
		touched_player.emit(player)
		stun()
		player.take_touch(self)


func _player_jogging_near() -> bool:
	var player := _get_player()
	return player != null and player.is_jogging \
		and player.global_position.distance_to(global_position) <= _t.wake_jog_distance


func _awake_in_room() -> int:
	var count := 0
	for other in get_tree().get_nodes_in_group("statue"):
		if other != self and other is Statue and other.room_id == room_id and other.is_awake():
			count += 1
	return count


func _camera_sees(camera: Camera3D, point: Vector3, space: PhysicsDirectSpaceState3D, exclude: Array[RID]) -> bool:
	if camera == null or camera.is_position_behind(point) or not camera.is_position_in_frustum(point):
		return false
	var size := camera.get_viewport().get_visible_rect().size
	var screen := camera.unproject_position(point)
	var margin := size * (1.0 - _t.screen_center_fraction) / 2.0
	if screen.x < margin.x or screen.x > size.x - margin.x or screen.y < margin.y or screen.y > size.y - margin.y:
		return false
	var query := PhysicsRayQueryParameters3D.create(camera.global_position, point, sight_mask, exclude)
	return space.intersect_ray(query).is_empty()


func _get_player() -> Player:
	if _player == null or not is_instance_valid(_player):
		_player = get_tree().get_first_node_in_group("player") as Player
	return _player


func _set_state(value: State) -> void:
	if value == state:
		return
	state = value
	if state != State.LOCKED:
		_dust.emitting = false
	state_changed.emit(state)


func _next_pose() -> void:
	if _poses.size() < 2:
		return
	var next := randi() % (_poses.size() - 1)
	if next >= current_pose:
		next += 1 # Always a different pose.
	_show_pose(next)


func _show_pose(index: int) -> void:
	current_pose = index
	for i in _poses.size():
		_poses[i].visible = i == index


func _update_label() -> void:
	if not _label.visible:
		return
	var text: String = State.keys()[state].capitalize()
	if state == State.LOCKED:
		text += " %.1f" % _lock_left
	elif state == State.STUNNED:
		text += " %.1f" % _stun_left
	elif state == State.DORMANT and wake_pending:
		text += " (waiting)"
	if is_seen:
		text += "\nSEEN"
	_label.text = text
	_label.modulate = [Color(0.6, 0.6, 0.6), Color(1, 0.35, 0.3), Color(0.45, 0.7, 1), Color(1, 0.85, 0.3)][state]
