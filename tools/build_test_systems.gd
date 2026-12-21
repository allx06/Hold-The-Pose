extends SceneTree
## Generates levels/test_systems.tscn: one room with every Phase 3 mechanic, built from the drop-in scenes.
## Run: Godot_v4.8-stable_win64_console.exe --headless --path . --script res://tools/build_test_systems.gd
##
## Layout (north = -Z): a 20 x 20 m room split by a wall at z = 0 with three doorways:
##   west  (x = -4): a Door Mai opens and closes
##   centre (x = 0): a plain doorway
##   east  (x = 4): a gate opened only while a statue stands on the plate at (7, 0, 5)
## The south half has a lamp; the north half is dark, with two mirrors and photo-only chalk writing.
## Statues: a practice model, a tall figure (too tall for the doorways) and a mirror-bound statue.

const OUT := "res://levels/test_systems.tscn"
const WORLD := 4

var root_node: Node3D


func _initialize() -> void:
	root_node = Node3D.new()
	root_node.name = "TestSystems"
	_build()
	var packed := PackedScene.new()
	var err := packed.pack(root_node)
	if err == OK:
		err = ResourceSaver.save(packed, OUT)
	print("build_test_systems: ", error_string(err))
	root_node.free()
	quit(0 if err == OK else 1)


func _own(node: Node) -> void:
	node.owner = root_node
	if node.scene_file_path.is_empty() or node == root_node:
		for child in node.get_children():
			_own(child)


func _add(parent: Node, node: Node) -> Node:
	parent.add_child(node)
	_own(node)
	return node


func _scene(parent: Node, path: String, name: String, pos: Vector3, props := {}) -> Node3D:
	var n: Node3D = load(path).instantiate()
	n.name = name
	n.position = pos
	for k in props:
		n.set(k, props[k])
	return _add(parent, n)


func _mat(color: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.roughness = 0.95
	return m


func _solid(parent: Node, name: String, size: Vector3, pos: Vector3, mat: Material) -> void:
	var body := StaticBody3D.new()
	body.name = name
	body.position = pos
	body.collision_layer = WORLD
	body.collision_mask = 0
	body.add_to_group("navigation_geometry", true)
	var mi := MeshInstance3D.new()
	mi.name = "Mesh"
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
	_add(parent, body)


func _build() -> void:
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.01, 0.01, 0.015)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.3, 0.3, 0.38)
	env.ambient_light_energy = 0.2
	var we := WorldEnvironment.new()
	we.name = "WorldEnvironment"
	we.environment = env
	_add(root_node, we)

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

	var plaster := _mat(Color(0.58, 0.55, 0.5))
	var walls := Node3D.new()
	walls.name = "Walls"
	_add(nav, walls)
	_solid(walls, "Floor", Vector3(20, 1, 20), Vector3(0, -0.5, 0), _mat(Color(0.3, 0.24, 0.19)))
	_solid(walls, "Ceiling", Vector3(20, 0.4, 20), Vector3(0, 3.7, 0), plaster)
	_solid(walls, "North", Vector3(20, 3.5, 0.4), Vector3(0, 1.75, -10.2), plaster)
	_solid(walls, "South", Vector3(20, 3.5, 0.4), Vector3(0, 1.75, 10.2), plaster)
	_solid(walls, "West", Vector3(0.4, 3.5, 20), Vector3(-10.2, 1.75, 0), plaster)
	_solid(walls, "East", Vector3(0.4, 3.5, 20), Vector3(10.2, 1.75, 0), plaster)
	# Divider at z = 0 with 1.6 m openings at x = -4, 0 and 4, lintels above 2.4 m.
	for seg in [[-10.0, -4.8], [-3.2, -0.8], [0.8, 3.2], [4.8, 10.0]]:
		var w: float = seg[1] - seg[0]
		_solid(walls, "Divider%d" % int(seg[0]), Vector3(w, 3.5, 0.4), Vector3((seg[0] + seg[1]) / 2.0, 1.75, 0), plaster)
	for x in [-4.0, 0.0, 4.0]:
		_solid(walls, "Lintel%d" % int(x), Vector3(1.6, 1.1, 0.4), Vector3(x, 2.95, 0), plaster)

	# Doors and doorways (drop-in scenes).
	var doors := Node3D.new()
	doors.name = "Doors"
	_add(root_node, doors)
	_scene(doors, "res://scenes/door.tscn", "WestDoor", Vector3(-4, 0, 0), {"is_open": true})
	_scene(doors, "res://scenes/door.tscn", "EastGate", Vector3(4, 0, 0), {"player_can_use": false})
	for x in [-4.0, 0.0, 4.0]:
		_scene(doors, "res://scenes/doorway.tscn", "Doorway%d" % int(x), Vector3(x, 0, 0))
	_scene(root_node, "res://scenes/pressure_plate.tscn", "GatePlate", Vector3(7, 0, 5), {"door_path": NodePath("../Doors/EastGate")})

	# Lamp in the south half.
	var lamp := Node3D.new()
	lamp.name = "Lamp"
	lamp.position = Vector3(0, 3.4, 6)
	_add(root_node, lamp)
	var light := OmniLight3D.new()
	light.name = "Light"
	light.light_color = Color(1, 0.8, 0.56)
	light.light_energy = 2.0
	light.omni_range = 7.0
	light.shadow_enabled = true
	_add(lamp, light)
	var zone: Area3D = load("res://scripts/statue/light_zone.gd").new()
	zone.name = "LightZone"
	zone.collision_layer = 0
	zone.collision_mask = 2
	zone.position = Vector3(0, -3.4, 0)
	var zcs := CollisionShape3D.new()
	zcs.name = "CollisionShape3D"
	var cyl := CylinderShape3D.new()
	cyl.radius = 2.5
	cyl.height = 3.4
	zcs.shape = cyl
	zcs.position = Vector3(0, 1.7, 0)
	zone.add_child(zcs)
	zone.set("light_path", NodePath("../Light"))
	_add(lamp, zone)

	# Mirrors and photo-only chalk writing in the dark north half.
	_scene(root_node, "res://scenes/mirror.tscn", "MirrorWest", Vector3(-6, 0, -7))
	_scene(root_node, "res://scenes/mirror.tscn", "MirrorEast", Vector3(6, 0, -7), {"rotation": Vector3(0, deg_to_rad(90), 0)})
	var chalk := Label3D.new()
	chalk.name = "ChalkWriting"
	chalk.text = "Ann"
	chalk.font_size = 160
	chalk.modulate = Color(0.95, 0.95, 0.9)
	chalk.position = Vector3(0, 1.6, -9.95)
	chalk.layers = 1 << 19 # Photo-only layer 20.
	_add(root_node, chalk)

	# Map rooms and a checkpoint (refills the camera).
	var south := _scene(root_node, "res://scenes/map_room.tscn", "SouthRoom", Vector3(0, 0, 5), {"room_id": &"systems_south", "display_name": "Test room (south)"})
	var north := _scene(root_node, "res://scenes/map_room.tscn", "NorthRoom", Vector3(0, 0, -5), {"room_id": &"systems_north", "display_name": "Test room (north)", "clue_id": &"test_clue"})
	for r in [south, north]:
		var box: BoxShape3D = r.get_node("CollisionShape3D").shape.duplicate()
		box.size = Vector3(20, 3, 10)
		r.get_node("CollisionShape3D").shape = box
	_scene(root_node, "res://scenes/room_checkpoint.tscn", "StartCheckpoint", Vector3(0, 0, 9), {"checkpoint_id": &"systems_start"})

	# Statues: each in its own room id so all three can hunt.
	var statue_scene: PackedScene = load("res://scenes/statue.tscn")
	var statues := Node3D.new()
	statues.name = "Statues"
	_add(root_node, statues)
	for d in [["PracticeModel", Vector3(-6, 0, -3), 0], ["TallFigure", Vector3(6, 0, -3), 2], ["MirrorBound", Vector3(0, 0, -5), 3]]:
		var s: Node3D = statue_scene.instantiate()
		s.name = d[0]
		s.position = d[1]
		s.set("kind", d[2])
		s.set("room_id", StringName("systems_" + d[0]))
		s.set("start_awake", true)
		_add(statues, s)

	var player: Node3D = load("res://scenes/player.tscn").instantiate()
	player.name = "Player"
	player.position = Vector3(0, 0, 8)
	_add(root_node, player)
	var hud: Node = load("res://ui/hud.tscn").instantiate()
	hud.name = "HUD"
	_add(root_node, hud)
	hud.set("player_path", NodePath("../Player"))
