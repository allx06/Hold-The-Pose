extends SceneTree
## Headless check for Phase 3.3 (mirrors and the mirror-bound statue) in levels/test_systems.tscn. Run:
## Godot_v4.8-stable_win64_console.exe --headless --path . --script res://tests/test_mirrors.gd

var _failures := 0
var player: Player

func _check(ok: bool, what: String) -> void:
	print(("PASS  " if ok else "FAIL  ") + what)
	if not ok:
		_failures += 1

func _frames(n: int) -> void:
	for i in n:
		await physics_frame

func _initialize() -> void:
	create_timer(60.0).timeout.connect(func() -> void: print("TIMEOUT"); quit(2))
	_run.call_deferred()

func _face(target: Vector3, extra_yaw_deg := 0.0) -> void:
	var d := target - player.global_position
	player.rotation.y = atan2(-d.x, -d.z) + deg_to_rad(extra_yaw_deg)
	player.get_node("Head").rotation.x = 0.0

func _run() -> void:
	var level: Node = load("res://levels/test_systems.tscn").instantiate()
	for s in level.get_node("Statues").get_children():
		s.start_awake = false
	root.add_child(level)
	current_scene = level
	player = level.get_node("Player")
	player.set_physics_process(false)
	level.get_node("Statues/PracticeModel").global_position = Vector3(-9, 0, 9)
	level.get_node("Statues/TallFigure").global_position = Vector3(9, 0, 9)
	var bound: Statue = level.get_node("Statues/MirrorBound")
	var west: Mirror = level.get_node("MirrorWest")
	var east: Mirror = level.get_node("MirrorEast")
	await _frames(20)

	_check(bound.kind == Statue.Kind.MIRROR_BOUND and get_nodes_in_group("mirror").size() == 2, "a mirror-bound statue and two mirrors")
	east.rotation.y = deg_to_rad(-90) # Facing the east wall, away from the statue.
	west.rotation.y = 0.0 # Facing the north wall.
	bound.global_position = Vector3(0, 0, -5)
	bound.wake()

	# Looking straight at it, in the flashlight, does nothing.
	player.global_position = Vector3(0, 0, -1.5)
	_face(bound.global_position)
	await _frames(5)
	_check(bound.is_visible_to_player and bound.is_lit and not bound.is_seen, "direct, lit look does not count for a mirror-bound statue")
	bound.set_physics_process(false)

	# Turn the east mirror toward it: 45 degree steps.
	east.interact(player)
	await create_timer(0.4).timeout
	_check(is_equal_approx(snappedf(rad_to_deg(east.rotation.y), 1.0), -45.0), "E turns a mirror by 45 degrees")
	for i in 3:
		east.turn()
		await create_timer(0.4).timeout
	var chest: Vector3 = bound.get_sight_points()[1]
	_check(east.pins(chest), "the turned mirror now faces the statue")
	player.global_position = Vector3(0, 0, 8)
	_face(Vector3(0, 0, 20)) # Mai looks away.
	bound.set_physics_process(true)
	await _frames(5)
	_check(bound.is_seen and bound.state == Statue.State.LOCKED, "a mirror aimed at it pins it while Mai looks away")
	var held_at := bound.global_position
	await create_timer(2.0).timeout
	_check(bound.state == Statue.State.LOCKED and bound.global_position.distance_to(held_at) < 0.01, "it stays pinned as long as the mirror sees it")
	for i in 2:
		east.turn()
		await create_timer(0.4).timeout
	await create_timer(0.8).timeout
	_check(not bound.is_seen and bound.state == Statue.State.HUNTING, "turning the mirror away frees it within half a second")

	# A wall between the mirror and the statue blocks the mirror's view.
	bound.set_physics_process(false)
	east.rotation.y = deg_to_rad(90)
	bound.global_position = Vector3(0, 0, -5)
	await _frames(3)
	_check(east.pins(bound.get_sight_points()[1]), "mirror sees the statue across the open room")
	var wall := StaticBody3D.new()
	wall.collision_layer = 4
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(0.2, 3, 3)
	shape.shape = box
	wall.add_child(shape)
	level.add_child(wall)
	wall.global_position = Vector3(3, 1.5, -6)
	await _frames(3)
	_check(not east.pins(bound.get_sight_points()[1]), "a wall in between blocks the mirror's view")
	wall.queue_free()
	east.rotation.y = deg_to_rad(-90)

	# Mai sees it reflected: the west mirror faces her, the statue is behind her.
	west.rotation.y = PI # Facing +Z (south).
	player.global_position = Vector3(-6, 0, -3.5)
	_face(west.get_surface_center())
	player.get_node("Head").rotation.x = 0.0
	bound.global_position = Vector3(-6, 0, -1.2)
	await _frames(3)
	var cam := player.get_camera()
	var pt: Vector3 = bound.get_sight_points()[1]
	_check(west.player_sees_reflection(cam, pt, [player.get_rid(), bound.get_rid()]), "Mai sees the statue behind her in the mirror")
	_face(west.get_surface_center(), 120.0)
	await _frames(2)
	_check(not west.player_sees_reflection(cam, pt, [player.get_rid(), bound.get_rid()]), "not when she looks away from the mirror")
	player.global_position = Vector3(-6, 0, -9)
	_face(west.get_surface_center())
	await _frames(2)
	_check(not west.player_sees_reflection(cam, pt, [player.get_rid(), bound.get_rid()]), "not from behind the mirror")

	print("\n%s: %d failure(s)" % ["OK" if _failures == 0 else "FAILED", _failures])
	quit(1 if _failures > 0 else 0)
