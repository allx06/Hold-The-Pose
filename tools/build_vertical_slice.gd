extends SceneTree
## Generates levels/vertical_slice.tscn: the Phase 2 vertical slice (entrance hall, hallway, classroom),
## with the story pieces the level script (scripts/levels/vertical_slice.gd) drives.
## Re-run after changing the numbers below, or edit the saved scene directly in the editor.
## Run: Godot_v4.8-stable_win64_console.exe --headless --path . --script res://tools/build_vertical_slice.gd
##
## Layout (metres, north = -Z). The player starts in the hall facing north.
##   Entrance hall  x -6..6     z -5..5        4.0 m high   front door in the south wall
##   Hallway        x -1.25..1.25  z -16.7..-5.6  3.0 m high
##   Classroom      x -5..5     z -25..-17.3   3.5 m high

const OUT := "res://levels/vertical_slice.tscn"
const WORLD := 4 # physics layer 3
const INTERACTABLE := 8 # physics layer 4
const LEVEL_SCRIPT := "res://scripts/levels/vertical_slice.gd"
const INSPECTABLE := preload("res://scripts/interaction/inspectable.gd")

var root_node: Node3D
var mats := {}


func _initialize() -> void:
	_build()
	var packed := PackedScene.new()
	var err := packed.pack(root_node)
	if err == OK:
		err = ResourceSaver.save(packed, OUT)
	print("build_vertical_slice: ", error_string(err))
	root_node.free()
	quit(0 if err == OK else 1)


func _mat(name: String, color: Color, emission := Color.BLACK) -> StandardMaterial3D:
	if not mats.has(name):
		var m := StandardMaterial3D.new()
		m.resource_name = name
		m.albedo_color = color
		m.roughness = 0.95
		if emission != Color.BLACK:
			m.emission_enabled = true
			m.emission = emission
			m.emission_energy_multiplier = 2.5
		mats[name] = m
	return mats[name]


func _own(node: Node) -> void:
	node.owner = root_node
	for child in node.get_children():
		if child.scene_file_path.is_empty():
			_own(child)
		else:
			child.owner = root_node


func _add(parent: Node, node: Node):
	parent.add_child(node)
	_own(node)
	return node


func _mesh_box(parent: Node, name: String, size: Vector3, pos: Vector3, mat: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = name
	var bm := BoxMesh.new()
	bm.size = size
	bm.material = mat
	mi.mesh = bm
	mi.position = pos
	return _add(parent, mi)


func _solid(parent: Node, name: String, size: Vector3, pos: Vector3, mat: Material,
		layer := WORLD, script: Script = null, nav := true) -> StaticBody3D:
	var body: StaticBody3D = StaticBody3D.new() if script == null else script.new()
	body.name = name
	body.position = pos
	body.collision_layer = layer
	body.collision_mask = 0
	if nav:
		body.add_to_group("navigation_geometry", true)
	var mi := MeshInstance3D.new()
	mi.name = "MeshInstance3D"
	var bm := BoxMesh.new()
	bm.size = size
	bm.material = mat
	mi.mesh = bm
	body.add_child(mi)
	var cs := CollisionShape3D.new()
	cs.name = "CollisionShape3D"
	var shape := BoxShape3D.new()
	shape.size = size
	cs.shape = shape
	body.add_child(cs)
	return _add(parent, body)


func _csg(parent: Node, name: String, size: Vector3, center: Vector3, op: CSGShape3D.Operation, mat: Material) -> void:
	var b := CSGBox3D.new()
	b.name = name
	b.size = size
	b.position = center
	b.operation = op
	b.material = mat
	_add(parent, b)


## Room interior from min corner to max corner (floor at y = 0).
func _room(parent: Node, name: String, min_c: Vector3, max_c: Vector3) -> void:
	_csg(parent, name, max_c - min_c, (min_c + max_c) / 2.0, CSGShape3D.OPERATION_SUBTRACTION, _mat("plaster", Color(0.58, 0.55, 0.5)))
	var floor_size := Vector3(max_c.x - min_c.x, 0.02, max_c.z - min_c.z)
	_mesh_box(parent.get_parent(), name + "Floor", floor_size, Vector3((min_c.x + max_c.x) / 2.0, 0.01, (min_c.z + max_c.z) / 2.0), _mat("floor", Color(0.3, 0.24, 0.19)))


func _lamp(parent: Node, name: String, pos: Vector3, zone_radius: float, energy: float) -> void:
	var lamp := Node3D.new()
	lamp.name = name
	lamp.position = pos
	_add(parent, lamp)
	_mesh_box(lamp, "Shade", Vector3(0.5, 0.15, 0.5), Vector3.ZERO, _mat("lamp", Color(0.15, 0.13, 0.11)))
	_mesh_box(lamp, "Bulb", Vector3(0.2, 0.1, 0.2), Vector3(0, -0.1, 0), _mat("bulb", Color(1, 0.86, 0.62), Color(1, 0.8, 0.5)))
	var light := OmniLight3D.new()
	light.name = "Light"
	light.position = Vector3(0, -0.3, 0)
	light.light_color = Color(1, 0.8, 0.56)
	light.light_energy = energy
	light.omni_range = pos.y + 1.5
	light.omni_attenuation = 1.4
	light.shadow_enabled = true
	_add(lamp, light)
	var zone: Area3D = load("res://scripts/statue/light_zone.gd").new()
	zone.name = "LightZone"
	zone.collision_layer = 0
	zone.collision_mask = 2
	zone.monitorable = false
	zone.position = Vector3(0, -pos.y, 0)
	var cs := CollisionShape3D.new()
	cs.name = "CollisionShape3D"
	var cyl := CylinderShape3D.new()
	cyl.radius = zone_radius
	cyl.height = pos.y
	cs.shape = cyl
	cs.position = Vector3(0, pos.y / 2.0, 0)
	zone.add_child(cs)
	zone.set("light_path", NodePath("../Light"))
	_add(lamp, zone)


func _text(node: Node, prompt: String, title: String, body: String, thought: String) -> void:
	node.set("interact_prompt", prompt)
	node.set("title", title)
	node.set("body", body)
	node.set("thought", thought)


func _build() -> void:
	root_node = Node3D.new()
	root_node.name = "VerticalSlice"
	root_node.set_script(load(LEVEL_SCRIPT))

	# Environment: dark, so the flashlight and lamps matter.
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.01, 0.01, 0.015)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.3, 0.3, 0.38)
	env.ambient_light_energy = 0.25
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.fog_enabled = true
	env.fog_light_color = Color(0.05, 0.05, 0.06)
	env.fog_density = 0.03
	var we := WorldEnvironment.new()
	we.name = "WorldEnvironment"
	we.environment = env
	_add(root_node, we)

	# --- Building shell (CSG): one solid block with the rooms and doorways cut out.
	var nav := NavigationRegion3D.new()
	nav.name = "NavigationRegion3D"
	var nm := NavigationMesh.new()
	nm.geometry_parsed_geometry_type = NavigationMesh.PARSED_GEOMETRY_STATIC_COLLIDERS
	nm.geometry_collision_mask = WORLD
	nm.geometry_source_geometry_mode = NavigationMesh.SOURCE_GEOMETRY_GROUPS_WITH_CHILDREN
	nm.geometry_source_group_name = &"navigation_geometry"
	nm.agent_height = 2.0
	nm.agent_radius = 0.5
	nm.agent_max_climb = 0.25
	nav.navigation_mesh = nm
	nav.set_script(load("res://scripts/levels/runtime_navmesh_bake.gd"))
	_add(root_node, nav)

	var building := CSGCombiner3D.new()
	building.name = "Building"
	building.use_collision = true
	building.collision_layer = WORLD
	building.collision_mask = 0
	building.add_to_group("navigation_geometry", true)
	_add(nav, building)
	_csg(building, "Shell", Vector3(13.2, 4.6, 31.2), Vector3(0, 2.0, -10.0), CSGShape3D.OPERATION_UNION, _mat("exterior", Color(0.25, 0.23, 0.21)))
	_room(building, "EntranceHall", Vector3(-6, 0, -5), Vector3(6, 4, 5))
	_room(building, "Hallway", Vector3(-1.25, 0, -16.7), Vector3(1.25, 3, -5.6))
	_room(building, "Classroom", Vector3(-5, 0, -25), Vector3(5, 3.5, -17.3))
	var trim := _mat("plaster", Color())
	_csg(building, "HallToHallwayDoorway", Vector3(1.6, 2.4, 1.0), Vector3(0, 1.2, -5.3), CSGShape3D.OPERATION_SUBTRACTION, trim)
	_csg(building, "HallwayToClassroomDoorway", Vector3(1.6, 2.4, 1.0), Vector3(0, 1.2, -17.0), CSGShape3D.OPERATION_SUBTRACTION, trim)
	_csg(building, "FrontDoorway", Vector3(1.8, 2.6, 1.0), Vector3(0, 1.3, 5.3), CSGShape3D.OPERATION_SUBTRACTION, trim)

	# --- Entrance hall props
	var hall := Node3D.new()
	hall.name = "EntranceHallProps"
	_add(nav, hall)
	var wood := _mat("wood", Color(0.36, 0.25, 0.17))
	var dark_wood := _mat("dark_wood", Color(0.22, 0.15, 0.1))
	_solid(root_node, "FrontDoor", Vector3(1.8, 2.6, 0.15), Vector3(0, 1.3, 5.15), dark_wood,
		WORLD | INTERACTABLE, load("res://scripts/interaction/locked_door.gd"), false)
	_solid(hall, "LedgerPodium", Vector3(0.6, 1.0, 0.5), Vector3(2.4, 0.5, 3.6), wood)
	var ledger := _solid(root_node, "Ledger", Vector3(0.45, 0.06, 0.32), Vector3(2.4, 1.03, 3.6), _mat("paper", Color(0.75, 0.7, 0.58)),
		INTERACTABLE, INSPECTABLE, false)
	_text(ledger, "Read the ledger", "After-hours ledger",
		"A column of names and times, the last entry three years old.\n(Text to be written in Phase 5.4.)",
		"Somebody should have signed out that night.")
	_solid(hall, "ReceptionDesk", Vector3(3.0, 1.0, 0.8), Vector3(-3.5, 0.5, 1.5), wood)
	_solid(hall, "BenchWest", Vector3(0.6, 0.45, 2.4), Vector3(-5.4, 0.225, -2.0), wood)
	_solid(hall, "BenchEast", Vector3(0.6, 0.45, 2.4), Vector3(5.4, 0.225, -2.0), wood)
	_solid(hall, "MemorialPlinth", Vector3(1.2, 1.2, 0.6), Vector3(3.5, 0.6, -4.4), _mat("stone", Color(0.45, 0.44, 0.42)))
	var memorial := _solid(root_node, "Memorial", Vector3(1.0, 0.7, 0.06), Vector3(3.5, 1.7, -4.67), _mat("brass", Color(0.45, 0.36, 0.18)),
		WORLD | INTERACTABLE, INSPECTABLE, false)
	_text(memorial, "Read the plaque", "Memorial plaque",
		"IN MEMORY OF THE SEVEN STUDENTS\nWHO WERE LOST IN THE STUDIO FIRE\n\n(seven names, to be written in Phase 5.4)",
		"Seven names. Why does it feel like one is missing?")

	# Ann's portrait on an easel (moves to the main studio in Phase 4.1). Inspecting it starts the story.
	_solid(hall, "PortraitEasel", Vector3(0.9, 1.1, 0.5), Vector3(-4.8, 0.55, -3.6), wood)
	var portrait := _solid(root_node, "Portrait", Vector3(0.08, 1.0, 0.8), Vector3(-4.8, 1.6, -3.6), _mat("canvas", Color(0.82, 0.78, 0.66)),
		WORLD | INTERACTABLE, INSPECTABLE, false)
	_text(portrait, "Draw on the portrait", "Unfinished portrait",
		"A girl's portrait, never finished: no eyes, no hands, only the outline of a face.\nThe pencil on the easel ledge is still sharp.",
		"She looks like she is waiting for someone to finish her.")
	_solid(hall, "Pillar1", Vector3(0.6, 4.0, 0.6), Vector3(-2.5, 2.0, -2.0), _mat("plaster", Color()))
	_solid(hall, "Pillar2", Vector3(0.6, 4.0, 0.6), Vector3(2.5, 2.0, -2.0), _mat("plaster", Color()))

	# --- Classroom props: 3 x 3 desks, teacher desk, chalkboard, a burned corner.
	var classroom := Node3D.new()
	classroom.name = "ClassroomProps"
	_add(nav, classroom)
	for row in 3:
		for col in 3:
			_solid(classroom, "Desk%d%d" % [row, col], Vector3(1.2, 0.75, 0.6),
				Vector3(-2.8 + col * 2.8, 0.375, -19.6 - row * 1.6), wood)
	var teacher_desk := _solid(classroom, "TeacherDesk", Vector3(1.8, 0.8, 0.8), Vector3(0, 0.4, -24.0), dark_wood)
	_mesh_box(classroom, "Chalkboard", Vector3(4.0, 1.4, 0.05), Vector3(0, 1.8, -24.95), _mat("chalkboard", Color(0.1, 0.16, 0.12)))
	_solid(classroom, "BurnedCabinet", Vector3(0.6, 2.0, 1.8), Vector3(-4.6, 1.0, -23.6), _mat("charred", Color(0.08, 0.07, 0.06)))
	_solid(classroom, "Easel", Vector3(0.8, 1.6, 0.6), Vector3(4.0, 0.8, -24.0), wood)
	# Teacher's desk drawer with Ann's sketchbook (opens when the plate in front of the desk is clear).
	var drawer: Node3D = load("res://scripts/interaction/drawer.gd").new()
	drawer.name = "Drawer"
	drawer.position = Vector3(0.45, 0.12, 0.1)
	drawer.set("open_offset", Vector3(0, 0, 0.5))
	_add(teacher_desk, drawer)
	_mesh_box(drawer, "Box", Vector3(0.6, 0.14, 0.6), Vector3.ZERO, _mat("drawer", Color(0.3, 0.2, 0.13)))
	var sketchbook := _solid(drawer, "Sketchbook", Vector3(0.3, 0.05, 0.22), Vector3(0, 0.1, 0.05), _mat("sketchbook", Color(0.55, 0.12, 0.1)),
		INTERACTABLE, load("res://scripts/interaction/clue.gd"), false)
	var sketch_shape: BoxShape3D = sketchbook.get_node("CollisionShape3D").shape
	sketch_shape.size = Vector3(0.45, 0.2, 0.4) # Easier to aim at than the thin book.
	_text(sketchbook, "Take the sketchbook", "Ann's sketchbook",
		"Page after page of the practice models, drawn from every side. In the margins: tiny eyes, sketched over and over until they look back.",
		"She drew them like they were alive.")
	sketchbook.set("clue_id", &"sketchbook")
	sketchbook.set("journal_text", "Ann's sketchbook, from the teacher's desk. She drew the statues like they were alive. (Ann's eyes)")

	var plate: Area3D = load("res://scripts/interaction/pressure_plate.gd").new()
	plate.name = "Plate"
	plate.position = Vector3(0, 0.0, -22.7)
	var plate_shape := CollisionShape3D.new()
	plate_shape.name = "CollisionShape3D"
	var plate_box := BoxShape3D.new()
	plate_box.size = Vector3(1.2, 0.6, 1.2)
	plate_shape.shape = plate_box
	plate_shape.position = Vector3(0, 0.3, 0)
	plate.add_child(plate_shape)
	_add(classroom, plate)
	_mesh_box(plate, "PlateMesh", Vector3(1.1, 0.03, 1.1), Vector3(0, 0.015, 0), _mat("plate", Color(0.35, 0.33, 0.3)))

	# --- Doors
	var classroom_door := _solid(root_node, "ClassroomDoor", Vector3(1.6, 2.4, 0.12), Vector3(0, 1.2, -17.0), dark_wood,
		WORLD | INTERACTABLE, load("res://scripts/interaction/locked_door.gd"), false)
	classroom_door.set("locked_prompt", "Locked from the inside?")

	# --- Lamps (each with a LightZone so statues under them count as lit). A lamp by each doorway
	# makes the doorway a safe threshold that statues never cross.
	var lamps := Node3D.new()
	lamps.name = "Lamps"
	_add(root_node, lamps)
	_lamp(lamps, "HallLampWest", Vector3(-3.5, 3.8, 0.0), 2.6, 2.2)
	_lamp(lamps, "HallLampEast", Vector3(3.5, 3.8, 2.5), 2.6, 2.2)
	_lamp(lamps, "HallwayLampSouth", Vector3(0, 2.8, -6.4), 1.2, 1.2)
	_lamp(lamps, "HallwayLampNorth", Vector3(0, 2.8, -15.9), 1.2, 1.2)
	_lamp(lamps, "ClassroomLampFront", Vector3(0, 3.3, -19.5), 2.2, 1.8)
	_lamp(lamps, "ClassroomLampBack", Vector3(2.5, 3.3, -23.0), 2.0, 1.6)
	var thresholds := Node3D.new()
	thresholds.name = "SafeThresholds"
	_add(root_node, thresholds)
	_threshold(thresholds, "HallDoorway", Vector3(0, 0, -5.3), "../../Lamps/HallwayLampSouth/Light")
	_threshold(thresholds, "ClassroomDoorway", Vector3(0, 0, -17.0), "../../Lamps/HallwayLampNorth/Light")

	_solid(hall, "BustPlinth", Vector3(0.6, 1.0, 0.6), Vector3(4.9, 0.5, 0.6), _mat("stone", Color()))

	# --- Statues: the tutorial bust in the hall, and two practice models in the classroom.
	var statue_scene: PackedScene = load("res://scenes/statue.tscn")
	var statues := Node3D.new()
	statues.name = "Statues"
	_add(root_node, statues)
	for data in [
			["TutorialBust", Vector3(4.9, 1.0, 0.6), PI / 2.0, &"entrance_hall", true], # on its plinth
			["StatueWest", Vector3(0, 0, -22.7), PI, &"classroom", false], # on the plate
			["StatueEast", Vector3(4.5, 0, -21.4), -2.4, &"classroom", false]]:
		var s: Node3D = statue_scene.instantiate()
		s.name = data[0]
		s.position = data[1]
		s.rotation.y = data[2]
		s.set("room_id", data[3])
		s.set("kind", 1 if data[4] else 0) # Statue.Kind.BUST or PRACTICE
		s.set("start_awake", data[4])
		_add(statues, s)

	# --- Story triggers and room checkpoints
	var triggers := Node3D.new()
	triggers.name = "Triggers"
	_add(root_node, triggers)
	_area(triggers, "ClassroomEntry", "res://scripts/levels/trigger_area.gd", Vector3(0, 1, -18.4), Vector3(3.0, 2.0, 1.2))
	_area(triggers, "SliceEnd", "res://scripts/levels/trigger_area.gd", Vector3(0, 1, -11.0), Vector3(2.5, 2.0, 2.0))
	var checkpoints := Node3D.new()
	checkpoints.name = "Checkpoints"
	_add(root_node, checkpoints)
	var hall_cp := _area(checkpoints, "EntranceHall", "res://scripts/levels/room_checkpoint.gd", Vector3(0, 1, -4.2), Vector3(2.0, 2.0, 0.8))
	hall_cp.set("checkpoint_id", &"entrance_hall")
	_marker(hall_cp, "Spawn", Vector3(0, -1, 0.8), PI)
	var class_cp := _area(checkpoints, "Classroom", "res://scripts/levels/room_checkpoint.gd", Vector3(0, 1, -16.2), Vector3(2.4, 2.0, 0.8))
	class_cp.set("checkpoint_id", &"classroom")
	_marker(class_cp, "Spawn", Vector3(0, -1, 0.4), 0.0)

	# --- Map rooms for the journal (drawn once visited; circled while their clue is missing).
	var map := Node3D.new()
	map.name = "MapRooms"
	_add(root_node, map)
	for r in [["EntranceHall", &"entrance_hall", "Entrance hall", &"", Vector3(-6, 0, -5), Vector3(6, 3, 5)],
			["Hallway", &"hallway", "Hallway", &"", Vector3(-1.25, 0, -16.7), Vector3(1.25, 3, -5.6)],
			["Classroom", &"classroom", "Classroom 2-B", &"sketchbook", Vector3(-5, 0, -25), Vector3(5, 3, -17.3)]]:
		var mn: Vector3 = r[4]
		var mx: Vector3 = r[5]
		var room := _area(map, r[0], "res://scripts/levels/map_room.gd", (mn + mx) / 2.0, mx - mn)
		room.set("room_id", r[1])
		room.set("display_name", r[2])
		room.set("clue_id", r[3])

	# --- Player and HUD
	var player: Node3D = load("res://scenes/player.tscn").instantiate()
	player.name = "Player"
	player.position = Vector3(0, 0, 3.0)
	_add(root_node, player)
	var hud: Node = load("res://ui/hud.tscn").instantiate()
	hud.name = "HUD"
	_add(root_node, hud)
	hud.set("player_path", NodePath("../Player"))


func _threshold(parent: Node, name: String, pos: Vector3, lamp_path: String) -> void:
	var t: Area3D = load("res://scripts/statue/safe_threshold.gd").new()
	t.name = name
	t.position = pos
	var cs := CollisionShape3D.new()
	cs.name = "CollisionShape3D"
	var box := BoxShape3D.new()
	box.size = Vector3(1.8, 2.4, 1.4)
	cs.shape = box
	cs.position = Vector3(0, 1.2, 0)
	t.add_child(cs)
	t.set("lamp_path", NodePath(lamp_path))
	_add(parent, t)


func _area(parent: Node, name: String, script_path: String, pos: Vector3, size: Vector3) -> Area3D:
	var a: Area3D = load(script_path).new()
	a.name = name
	a.position = pos
	var cs := CollisionShape3D.new()
	cs.name = "CollisionShape3D"
	var box := BoxShape3D.new()
	box.size = size
	cs.shape = box
	a.add_child(cs)
	return _add(parent, a)


func _marker(parent: Node, name: String, pos: Vector3, yaw: float) -> void:
	var m := Marker3D.new()
	m.name = name
	m.position = pos
	m.rotation.y = yaw
	_add(parent, m)
