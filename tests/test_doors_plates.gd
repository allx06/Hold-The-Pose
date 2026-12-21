extends SceneTree
## Headless check for Phase 3.2 (doors, plates, doorway blocking) in levels/test_systems.tscn. Run:
## Godot_v4.8-stable_win64_console.exe --headless --path . --script res://tests/test_doors_plates.gd

var _failures := 0
var level: Node
var player: Player
var region: NavigationRegion3D

func _check(ok: bool, what: String) -> void:
	print(("PASS  " if ok else "FAIL  ") + what)
	if not ok:
		_failures += 1

func _frames(n: int) -> void:
	for i in n:
		await physics_frame

func _initialize() -> void:
	create_timer(90.0).timeout.connect(func() -> void: print("TIMEOUT"); quit(2))
	_run.call_deferred()

func _wait_bake() -> void:
	await _frames(40) # door move (0.5 s)
	for i in 300:
		if not region.is_baking():
			break
		await physics_frame
	await _frames(5)

func _path(a: Vector3, b: Vector3) -> PackedVector3Array:
	return NavigationServer3D.map_get_path(player.get_world_3d().navigation_map, a, b, true)

func _passes_near(path: PackedVector3Array, p: Vector3) -> bool:
	for i in range(1, path.size()):
		var a := path[i - 1]
		var b := path[i]
		var closest := Geometry3D.get_closest_point_to_segment(p, a, b)
		if Vector2(closest.x - p.x, closest.z - p.z).length() < 0.8:
			return true
	return false

func _run() -> void:
	level = load("res://levels/test_systems.tscn").instantiate()
	for s in level.get_node("Statues").get_children():
		s.start_awake = false
	root.add_child(level)
	current_scene = level
	player = level.get_node("Player")
	player.set_physics_process(false)
	region = level.get_node("NavigationRegion3D")
	var parking := [Vector3(-9, 0, -9), Vector3(9, 0, -9), Vector3(-9, 0, 9)]
	var statues := level.get_node("Statues").get_children()
	for i in statues.size():
		statues[i].global_position = parking[i]
	await _wait_bake()

	var door: Door = level.get_node("Doors/WestDoor")
	var gate: Door = level.get_node("Doors/EastGate")
	var plate: PressurePlate = level.get_node("GatePlate")

	# A door Mai can close.
	_check(door.is_open and door.interact_prompt == "Close", "west door starts open (prompt: Close)")
	_check(_passes_near(_path(Vector3(-4, 0, 4), Vector3(-4, 0, -4)), Vector3(-4, 0, 0)), "statue paths go through the open door")
	player.global_position = Vector3(-4, 0, 0.1)
	await _frames(3)
	_check(not door.set_open(false) and door.is_open, "it will not close on Mai standing in the doorway")
	player.global_position = Vector3(-4, 0, 3)
	await _frames(3)
	door.interact(player)
	_check(not door.is_open and door.collision_layer & 4, "E closes it and it becomes solid")
	await _wait_bake()
	var around := _path(Vector3(-4, 0, 4), Vector3(-4, 0, -4))
	_check(not _passes_near(around, Vector3(-4, 0, 0)) and around.size() > 1, "after closing, statue paths go around it")

	# A hunting statue on the far side never comes through the closed door.
	var hunter: Statue = statues[0]
	hunter.global_position = Vector3(-4, 0, -1.4)
	hunter.wake()
	gate.set_open(false)
	var leaked := false
	for i in 120:
		await physics_frame
		var p := hunter.global_position
		if p.z > -0.2 and p.x < -3.0 and p.x > -5.0:
			leaked = true
	_check(not leaked, "a closed door blocks the statue behind it")
	hunter.state = Statue.State.DORMANT
	hunter.global_position = parking[0]
	door.set_open(true)

	# Pressure plate drives the gate.
	_check(not gate.is_open and gate.interact_prompt == "", "the east gate starts closed and Mai cannot open it")
	var lure: Statue = statues[1]
	lure.global_position = Vector3(7, 0, 5)
	await _frames(5)
	_check(plate.pressed and gate.is_open, "a statue standing on the plate opens the gate")
	lure.global_position = parking[1]
	await _frames(5)
	_check(not plate.pressed and not gate.is_open, "luring it off closes the gate again")
	plate.mode = PressurePlate.Mode.CLOSE_WHILE_PRESSED
	plate._drive_door()
	await _frames(2)
	_check(gate.is_open, "a CLOSE_WHILE_PRESSED plate keeps its door open until pressed")
	plate.mode = PressurePlate.Mode.OPEN_WHILE_PRESSED
	plate._drive_door()

	# A locked statue in a doorway blocks another statue's way through.
	door.set_open(false)
	await _wait_bake()
	var blocker: Statue = statues[0]
	blocker.global_position = Vector3(0, 0, 0)
	blocker.set_physics_process(false)
	var follower: Statue = statues[1]
	follower.global_position = Vector3(0, 0, -4)
	player.global_position = Vector3(0, 0, 4)
	player.rotation.y = 0.0 # Looking north, away from... (both statues are north of Mai, unlit there)
	player.get_flashlight().set_on(false)
	follower.wake()
	var crossed := false
	for i in 180:
		await physics_frame
		if follower.global_position.z > -0.3:
			crossed = true
	_check(not crossed and follower.global_position.distance_to(blocker.global_position) >= 1.1,
		"a statue held in the doorway blocks the one behind it (closest z %.2f)" % follower.global_position.z)

	print("\n%s: %d failure(s)" % ["OK" if _failures == 0 else "FAILED", _failures])
	quit(1 if _failures > 0 else 0)
