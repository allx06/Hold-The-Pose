extends SceneTree
## Headless check for Phase 4.1 (school layout and unlock order) in levels/school.tscn. Run:
## Godot_v4.8-stable_win64_console.exe --headless --path . --script res://tests/test_school_layout.gd

const SCHOOL := "res://levels/school.tscn"
const ROOMS := {
	"classroom": Vector3(-6.5, 0, -11), "plaster room": Vector3(-6.5, 0, -23.5), "main studio": Vector3(7.5, 0, -12),
	"sculpture hall (2F)": Vector3(5.9, 4.5, -39), # its side corridor: the hall itself is cut off for statues, "basement": Vector3(-3, -4.5, -40),
}

var _failures := 0
var gs: Node
var level: Node
var player: Player

func _check(ok: bool, what: String) -> void:
	print(("PASS  " if ok else "FAIL  ") + what)
	if not ok:
		_failures += 1

func _frames(n: int) -> void:
	for i in n:
		await physics_frame

func _initialize() -> void:
	create_timer(150.0).timeout.connect(func() -> void: print("TIMEOUT"); quit(2))
	_run.call_deferred()

func _load() -> void:
	if level:
		level.queue_free()
		await process_frame
	level = load(SCHOOL).instantiate()
	root.add_child(level)
	current_scene = level
	player = level.get_node("Player")
	var region: NavigationRegion3D = level.get_node("NavigationRegion3D")
	await _frames(5)
	for i in 600:
		if not region.is_baking():
			break
		await physics_frame
	await _frames(5)

func _walk(start: Vector3, yaw: float, seconds: float) -> Vector3:
	player.global_position = start
	player.rotation.y = yaw
	player.velocity = Vector3.ZERO
	await _frames(2)
	Input.action_press("move_forward")
	await create_timer(seconds).timeout
	Input.action_release("move_forward")
	await _frames(5)
	return player.global_position

func _close_inspect() -> void:
	var hud := level.get_node_or_null("HUD")
	if hud and hud.is_inspecting:
		hud.close_inspect()
	paused = false

func _run() -> void:
	gs = root.get_node("GameState")
	gs.new_game()
	await _load()
	var map_rid := player.get_world_3d().navigation_map

	# Every room can be reached on the navmesh from the entrance hall (doors are gates, not navmesh holes).
	for room in ROOMS:
		var target: Vector3 = ROOMS[room]
		var path := NavigationServer3D.map_get_path(map_rid, Vector3(0, 0, 3), target, true)
		var reached := path.size() > 1 and path[path.size() - 1].distance_to(target) < 1.0
		_check(reached, "the navmesh reaches the %s" % room)

	# Mai can climb the stairs both ways (gate opened for this check, then closed again).
	var gate: LockedDoor = level.get_node("StairGate")
	gate.collision_layer = 0
	var top := await _walk(Vector3(6.05, 0, -21.5), 0.0, 4.5)
	_check(top.y > 4.3 and top.z < -32.0, "Mai walks up the stairs to the 2nd floor (%.1f, %.1f)" % [top.y, top.z])
	gate.collision_layer = 4 | 8
	var bottom := await _walk(Vector3(3.15, 0, -21.5), 0.0, 4.5)
	_check(bottom.y < -4.3 and bottom.z < -31.5, "Mai walks down the stairs to the basement door (%.1f, %.1f)" % [bottom.y, bottom.z])
	var blocked := await _walk(Vector3(6.05, 0, -21.5), 0.0, 3.0)
	_check(blocked.y < 0.5 and blocked.z > -23.5, "the chained stair gate stops her")

	# A hallway lamp and a safe threshold at every doorway.
	var thresholds := level.get_node("SafeThresholds").get_children()
	var all_lit := thresholds.size() == 7
	for t in thresholds:
		all_lit = all_lit and t.is_active()
	_check(all_lit, "all 7 doorways have a lit safe threshold")
	var hallway_zone_ok := true
	for t in thresholds:
		var lamp: Node3D = t.get_node(t.lamp_path).get_parent()
		hallway_zone_ok = hallway_zone_ok and Vector2(lamp.global_position.x - t.global_position.x, lamp.global_position.z - t.global_position.z).length() < 1.5
	_check(hallway_zone_ok, "each doorway's lamp hangs right beside it")

	# The portrait is in the main studio and starts the story.
	var portrait: Inspectable = level.get_node("Portrait")
	var p := portrait.global_position
	_check(p.x > 1.9 and p.x < 13.5 and p.z > -17 and p.z < -7, "Ann's portrait is in the main studio")
	var classroom_door: LockedDoor = level.get_node("ClassroomDoor")
	_check(classroom_door.locked, "classroom door locked before the story starts")
	portrait.interact(player)
	_close_inspect()
	await _frames(3)
	_check(gs.has_flag(&"story_started") and level.get_node("FrontDoor").locked and not classroom_door.locked,
		"the portrait starts the story: front door slams, classroom unlocks")

	# Plaster room needs the key from the classroom drawer.
	var plaster_door: LockedDoor = level.get_node("PlasterDoor")
	plaster_door.interact(player)
	_check(plaster_door.locked, "the plaster room stays locked without the key")
	var key: KeyItem = level.get_node("NavigationRegion3D/ClassroomProps/TeacherDesk/Drawer/PlasterKey")
	_check(key.collision_layer == 0, "the key is hidden in the closed drawer")
	var plate_statue: Statue = level.get_node("Statues/ClassroomPlate")
	plate_statue.global_position = Vector3(-6, 0, -9)
	await _frames(5)
	_check(key.collision_layer == 8, "luring the statue off the plate opens the drawer: key in reach")
	key.interact(player)
	await _frames(2)
	_check(gs.has_flag(&"plaster_key") and not is_instance_valid(key), "Mai takes the plaster room key")
	plaster_door.interact(player)
	await _frames(2)
	_check(not plaster_door.locked and gs.has_flag(&"plaster_open"), "the key opens the plaster room")

	# Stair gate after the plaster room's clue; basement after the third clue.
	_check(gate.locked, "stair gate still chained")
	level.get_node("ClassPhoto").interact(player)
	_close_inspect()
	await _frames(2)
	_check(not gate.locked and gs.has_flag(&"stair_gate_open"), "the class photo opens the stair gate")
	var basement: LockedDoor = level.get_node("BasementDoor")
	gs.add_clue(&"sketchbook")
	await _frames(2)
	_check(basement.locked, "basement still locked with two clues")
	level.get_node("TeachersLetter").interact(player)
	_close_inspect()
	await _frames(2)
	_check(not basement.locked and gs.has_flag(&"fire_bell_rang"), "the third clue rings the fire bell and opens the basement")

	# A restart keeps everything open.
	gs.set_checkpoint(&"sculpture_hall", Transform3D(Basis(), Vector3(6.05, 4.5, -32.4)))
	await _load()
	_check(not level.get_node("ClassroomDoor").locked and not level.get_node("PlasterDoor").locked
		and not level.get_node("StairGate").locked and not level.get_node("BasementDoor").locked,
		"after a restart every door Mai opened is still open")
	_check(player.global_position.distance_to(Vector3(6.05, 4.5, -32.4)) < 0.3, "and she respawns at the sculpture hall checkpoint")

	# Journal map knows all eight rooms.
	_check(get_nodes_in_group(&"map_room").size() == 8, "8 map rooms for the journal")

	print("\n%s: %d failure(s)" % ["OK" if _failures == 0 else "FAILED", _failures])
	quit(1 if _failures > 0 else 0)
