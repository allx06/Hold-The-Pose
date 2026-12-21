extends SceneTree
## Headless check for Phase 2.1 (graybox of the entrance hall, hallway and classroom). Run:
## Godot_v4.8-stable_win64_console.exe --headless --path . --script res://tests/test_slice_graybox.gd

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
	create_timer(120.0).timeout.connect(func() -> void: print("TIMEOUT"); quit(2))
	_run.call_deferred()

func _flat(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length()

func _look_at(target: Vector3) -> void:
	var eye := player.get_camera().global_position
	var d := target - eye
	player.rotation.y = atan2(-d.x, -d.z)
	player.get_node("Head").rotation.x = atan2(d.y, Vector2(d.x, d.z).length())

## Walks the player along a navmesh path with the real movement code. Returns true if it arrives.
func _walk_to(target: Vector3, max_seconds: float) -> bool:
	var map := player.get_world_3d().navigation_map
	var path := NavigationServer3D.map_get_path(map, player.global_position, target, true)
	var i := 0
	Input.action_press("move_forward")
	for f in roundi(max_seconds * Engine.physics_ticks_per_second):
		await physics_frame
		while i < path.size() and _flat(player.global_position, path[i]) < 0.4:
			i += 1
		if i >= path.size():
			break
		var d := path[i] - player.global_position
		player.rotation.y = atan2(-d.x, -d.z)
	Input.action_release("move_forward")
	return _flat(player.global_position, target) < 0.8

func _run() -> void:
	var level: Node = load("res://levels/vertical_slice.tscn").instantiate()
	root.add_child(level)
	current_scene = level
	player = level.get_node("Player")
	player.reload_on_death = false
	for s in level.get_node("Statues").get_children():
		s.set_physics_process(false) # This test checks the layout only.
	await _frames(30)

	var region: NavigationRegion3D = level.get_node("NavigationRegion3D")
	var polys := region.navigation_mesh.get_polygon_count()
	_check(polys > 0, "navmesh baked (%d polygons)" % polys)
	_check(player.is_on_floor(), "player spawns on the hall floor")

	# The classroom door is locked until the story starts.
	var classroom_door: LockedDoor = level.get_node("ClassroomDoor")
	_check(classroom_door.locked and classroom_door.collision_layer != 0, "classroom door starts locked")
	classroom_door.open()
	await _frames(60)

	# Rooms are connected for statues (navmesh) and for the player (real walking).
	var map := player.get_world_3d().navigation_map
	var classroom_center := Vector3(1.4, 0, -21.4) # aisle between desks
	var path := NavigationServer3D.map_get_path(map, player.global_position, classroom_center, true)
	_check(path.size() > 1 and _flat(path[path.size() - 1], classroom_center) < 0.6, "navmesh path from the hall to the classroom")
	var arrived := await _walk_to(Vector3(0, 0, -18.6), 20.0)
	_check(arrived, "player walks hall -> hallway -> classroom (reached z %.1f)" % player.global_position.z)
	arrived = await _walk_to(Vector3(0, 0, 2.0), 20.0)
	_check(arrived, "player walks back to the hall")

	# Locked front door.
	var door: LockedDoor = level.get_node("FrontDoor")
	player.global_position = Vector3(0, 0, 3.6)
	player.rotation.y = PI
	player.get_node("Head").rotation.x = 0
	Input.action_press("move_forward")
	await _frames(90)
	Input.action_release("move_forward")
	_check(player.global_position.z < 4.9, "front door blocks the way out (z %.2f)" % player.global_position.z)
	_check(player.interact_target == door, "crosshair finds the front door")
	_check(door.interact_prompt == "Locked", "front door prompt says Locked")
	player.try_interact()
	await _frames(20)
	_check(door.locked and door.collision_layer != 0, "interacting does not open the locked door")

	# Inspectable story objects in the hall.
	var game_state: Node = root.get_node("GameState")
	var shown: Array[String] = []
	game_state.inspect_requested.connect(func(title: String, _b: String, _t: String) -> void: shown.append(title))
	for item in [["Ledger", Vector3(2.4, 0, 2.5)], ["Memorial", Vector3(3.5, 0, -3.5)], ["Portrait", Vector3(-3.6, 0, -3.6)]]:
		player.global_position = item[1]
		player.velocity = Vector3.ZERO
		await _frames(3)
		_look_at(level.get_node(item[0]).global_position)
		await _frames(3)
		var found: bool = player.interact_target != null and player.interact_target.name == item[0]
		var count := shown.size()
		player.try_interact()
		_close_inspect()
		_check(found and shown.size() == count + 1, "crosshair finds the %s and it opens the inspect view (\"%s\")" % [item[0], shown.back() if shown.size() > count else ""])

	# Lamps: one by each doorway, plus room lamps; both doorways are safe thresholds while lit.
	var zones := level.find_children("LightZone", "Area3D", true, false)
	var lights_on := zones.all(func(z: Node) -> bool: return z.enabled and z.get_node(z.light_path).visible)
	_check(zones.size() == 6 and lights_on, "6 lamps, each lit with a light zone (%d)" % zones.size())
	var thresholds := get_nodes_in_group("safe_threshold")
	_check(thresholds.size() == 2 and thresholds.all(func(t: Node) -> bool: return t.is_active()), "both doorways are lit safe thresholds")
	_check(thresholds.any(func(t: Node) -> bool: return t.contains_point(Vector3(0, 0, -17.0))) and thresholds.any(func(t: Node) -> bool: return t.contains_point(Vector3(0, 0, -5.3))),
		"the thresholds cover the hall and classroom doorways")

	# Statues: the tutorial bust in the hall, two practice models in the classroom dark.
	var bust: Statue = level.get_node("Statues/TutorialBust")
	_check(bust.stationary and bust.start_awake, "tutorial bust is awake and only turns")
	for n in ["StatueWest", "StatueEast"]:
		var s: Statue = level.get_node("Statues/" + n)
		var p: Vector3 = s.global_position
		var inside := p.z < -17.3 and p.z > -25 and absf(p.x) < 5
		var to_hall := NavigationServer3D.map_get_path(map, p, Vector3(0, 0, 0), true)
		_check(inside and not s.is_in_light_zone() and s.room_id == &"classroom" and not s.start_awake,
			"%s is Dormant in the classroom, out of the lamp light" % n)
		_check(to_hall.size() > 1 and _flat(to_hall[to_hall.size() - 1], Vector3.ZERO) < 0.6, "%s has a path to the hall" % n)
	var plate: PressurePlate = level.get_node("NavigationRegion3D/ClassroomProps/Plate")
	await _frames(5)
	_check(plate.pressed, "StatueWest stands on the plate in front of the teacher's desk")

	_check(level.get_node("Checkpoints").get_child_count() == 2, "checkpoints at the hall and classroom doorways")

	print("\n%s: %d failure(s)" % ["OK" if _failures == 0 else "FAILED", _failures])
	quit(1 if _failures > 0 else 0)


## Inspecting pauses the game until the HUD's inspect view is closed, as a player would with E.
func _close_inspect() -> void:
	var hud := current_scene.get_node_or_null(^"HUD") if current_scene else null
	if hud == null:
		hud = get_first_node_in_group(&"hud")
	if hud and hud.is_inspecting:
		hud.close_inspect()
