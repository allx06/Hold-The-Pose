extends SceneTree
## Headless check for Phase 1.4. Run:
## Godot_v4.8-stable_win64_console.exe --headless --path . --script res://tests/test_statue_movement.gd

var _failures := 0
var player: Player
var statue: Statue
var light: Flashlight

func _check(ok: bool, what: String) -> void:
	print(("PASS  " if ok else "FAIL  ") + what)
	if not ok:
		_failures += 1

func _frames(n: int) -> void:
	for i in n:
		await physics_frame

func _seconds(s: float) -> void:
	await _frames(roundi(s * Engine.physics_ticks_per_second))

func _initialize() -> void:
	create_timer(90.0).timeout.connect(func() -> void: print("TIMEOUT"); quit(2))
	_run.call_deferred()

func _place(pos: Vector3, target: Vector3, extra_yaw_deg := 0.0) -> void:
	player.global_position = pos
	player.velocity = Vector3.ZERO
	var d := target - pos
	player.rotation.y = atan2(-d.x, -d.z) + deg_to_rad(extra_yaw_deg)
	player.get_node("Head").rotation.x = 0.0

func _flat_distance(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length()

func _run() -> void:
	var level: Node = load("res://levels/test_statue.tscn").instantiate()
	root.add_child(level)
	player = level.get_node("Player")
	statue = level.get_node("Statue")
	light = player.get_flashlight()
	player.reload_on_death = false
	await _frames(20)

	var region: NavigationRegion3D = level.get_node("NavigationRegion3D")
	_check(region.navigation_mesh.get_polygon_count() > 0, "navmesh baked when the level loads (%d polygons)" % region.navigation_mesh.get_polygon_count())

	# Watched in the light: holds still.
	light.set_on(true)
	statue.global_position = Vector3(0, 0, -4)
	_place(Vector3(0, 0, 5), statue.global_position)
	await _frames(5)
	var held := statue.global_position
	await _seconds(2.0)
	_check(statue.is_frozen and statue.global_position.distance_to(held) < 0.01, "stays still for 2 s while watched in light")

	# Flashlight off: comes for the player and changes pose.
	var pose_before := statue.current_pose
	var gap_before := _flat_distance(statue.global_position, player.global_position)
	light.set_on(false)
	await _seconds(1.0)
	var gap_after := _flat_distance(statue.global_position, player.global_position)
	_check(gap_before - gap_after > 2.5, "moves toward the player in the dark (%.1f m closer in 1 s)" % (gap_before - gap_after))
	_check(statue.current_pose != pose_before, "snapped to a new pose when it unfroze (%d -> %d)" % [pose_before, statue.current_pose])

	# Light back on: stops dead.
	light.set_on(true)
	await _frames(3)
	held = statue.global_position
	await _seconds(1.0)
	_check(statue.is_frozen and statue.global_position.distance_to(held) < 0.01, "stops the moment it is lit again")

	# Looking away: it moves even with the light on.
	_place(player.global_position, statue.global_position, 180.0)
	held = statue.global_position
	await _seconds(0.5)
	_check(statue.global_position.distance_to(held) > 1.0, "moves when the player looks away")
	_place(player.global_position, statue.global_position)
	await _frames(3)

	# "Weeping angel" rule: frozen whenever seen, even in the dark.
	statue.require_light = false
	light.set_on(false)
	statue.global_position = Vector3(0, 0, -4)
	_place(Vector3(0, 0, 5), statue.global_position)
	await _frames(5)
	held = statue.global_position
	await _seconds(1.0)
	_check(statue.is_frozen and statue.global_position.distance_to(held) < 0.01, "require_light off: watched in the dark -> frozen")
	_place(Vector3(0, 0, 5), statue.global_position, 180.0)
	await _seconds(0.5)
	_check(statue.global_position.distance_to(held) > 1.0, "require_light off: still moves when not watched")
	statue.require_light = true
	light.set_on(true)

	# Pathfinding: walks around the pillar instead of into it.
	statue.global_position = Vector3(-3, 0, -2.5)
	_place(Vector3(-3, 0, 3), statue.global_position, 180.0)
	var closest := INF
	for i in roundi(4.0 * Engine.physics_ticks_per_second):
		await physics_frame
		closest = minf(closest, _flat_distance(statue.global_position, player.global_position))
		if player.is_dead:
			break
	_check(closest < 1.2, "paths around the pillar to reach the player (closest %.2f m)" % closest)
	_check(absf(statue.global_position.x + 3.0) > 0.3 or player.is_dead, "went around, not through, the pillar")

	print("\n%s: %d failure(s)" % ["OK" if _failures == 0 else "FAILED", _failures])
	quit(1 if _failures > 0 else 0)
