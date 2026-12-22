extends "res://tools/build_vertical_slice.gd"
## Generates levels/school.tscn: the whole school in graybox (Phase 4.1), driven by scripts/levels/school.gd.
## Uses the vertical slice builder's helpers. Run:
## Godot_v4.8-stable_win64_console.exe --headless --path . --script res://tools/build_school.gd
##
## Layout (metres, north = -Z, ground floor at y = 0):
##   Entrance hall   x -6..6        z -5..5        front door in the south wall
##   Hallway (hub)   x -1.5..1.5    z -34..-5.6    a lamp at every doorway
##   Classroom       x -11.5..-1.9  z -15.5..-7    west of the hub, door at z -11
##   Plaster room    x -11.5..-1.9  z -29..-18     west, door at z -23.5 (key from the classroom)
##   Main studio     x 1.9..13.5    z -17..-7      east, door at z -12 (Ann's portrait)
##   Stairwell       x 1.9..7.5     z -33..-20     east, door at z -21.5; ramp up (gate) and ramp down
##   Sculpture hall  x 4.5..16      z -46..-33.5   2nd floor, y 4.5
##   Basement        x -10..4.4     z -46..-33.5   y -4.5, no light

const SCHOOL_OUT := "res://levels/school.tscn"
const SCHOOL_SCRIPT := "res://scripts/levels/school.gd"
const UPPER := 4.5
const LOWER := -4.5
## The seven students on the memorial and the sign-in sheet (story text, Phase 5.4). Ann is not among them.
const VICTIMS := ["Paolo Aquino", "Bea Lim", "Carmen Diaz", "Joel Navarro", "Lia Tan", "Miguel Ramos", "Nina Velasco"]
const SIGN_IN_TIMES := ["6:05 PM", "6:12 PM", "6:30 PM", "6:31 PM", "7:02 PM", "7:15 PM", "7:48 PM"]
## Optional notes (Phase 5.4): [node name, position, yaw, title, body, thought]. Not needed to finish;
## they hint at the fire and at Ann being overlooked.
const NOTES := [
	# Entrance hall
	["NoteDemolition", Vector3(-3.1, 1.01, 1.5), 0.3, "Demolition notice (office copy)",
		"HOLLIS SCHOOL OF ART\nThe building is condemned and will be demolished. All remaining contents are to be disposed of with the structure.\n\nNo items will be recovered.", "Everything here goes in seven days."],
	["NoteCleaning", Vector3(-5.4, 0.46, -2.6), 0.0, "Cleaning schedule",
		"Mon: halls, stairs\nWed: studio (DO NOT move the easels)\nFri: classroom 2-B\n\nNote from J.: the statues in the hall face the wall. I turn them back every morning. Somebody keeps turning them round.", ""],
	["NoteLostFound", Vector3(4.3, 0.01, 2.4), 0.5, "Lost and found",
		"1 scarf (green)\n1 umbrella\n12 pencils, all sharpened, left on the studio easel every night for a month. Owner never came.", "Every night for a month."],
	# Classroom
	["NoteComplaint", Vector3(-4.8, 0.76, -8.4), 0.2, "Complaint slip",
		"To the office: I left my bag in 2-B after class and came back at 8. The plaster models were all facing the door. They face the windows. I did not imagine it. - B. Lim", "Bea Lim. She's on the plaque."],
	["NoteSeating", Vector3(-7.2, 0.76, -13.2), -0.1, "Seating chart, Drawing II",
		"Twenty desks, twenty names in neat capitals. The back row, last seat, is blank. Someone has drawn a tiny statue in the empty box.", ""],
	["NoteSupplies", Vector3(-4.6, 0.76, -13.5), 0.4, "Supply order",
		"Charcoal x 40\nKneaded erasers x 40\nFixative x 12\nPlaster (casting) x 6 bags - for Ms. Reyes, figure models", ""],
	# Plaster room
	["NoteCastingLog", Vector3(-6.4, 0.86, -19.1), 0.1, "Casting log",
		"Model 4: arm re-cast (cracked)\nModel 6: face sanded smooth, too 'expressive' - Ms. R.\nModel 7: moved again overnight. Not funny.", "Too expressive. So they took the faces off."],
	["NoteGuard", Vector3(-8.5, 0.01, -27.6), 0.6, "Night guard's note",
		"Plaster room light left on again. Third time. Somebody stays late and never signs the book. Saw a girl at the shelves once. When I called out, she was gone.", ""],
	["NoteMirrors", Vector3(-5.0, 0.86, -19.3), -0.2, "Mirror exercise",
		"Drawing II, week 6: draw the model only from its reflection. You will find you see it better when you are not staring straight at it.", "Look at it without looking at it."],
	# Main studio
	["NoteTimetable", Vector3(3.0, 0.01, -16.2), 0.3, "Life drawing timetable",
		"Tue / Thu 6 to 9 PM, studio open late.\nSign the studio sheet on arrival.\nLast student out turns off the lamps and the kiln.", "Sign the sheet. She didn't."],
	["NoteFireDrill", Vector3(6.5, 0.61, -9.0), 0.0, "Fire drill card",
		"In case of fire: leave by the front stairs. Your teacher will count you against the sign-in sheet.\n\nIf you are not on the sheet, nobody knows you are here.", ""],
	["NoteTornSketch", Vector3(12.0, 0.01, -16.3), -0.5, "Torn sketch",
		"A practice model, drawn in a few sure lines. In the corner, very small, the start of a signature: just a looping \"A\".", "She never finished her name either."],
	# Sculpture hall
	["NoteFreight", Vector3(5.3, UPPER + 0.01, -40.0), 0.0, "Corridor sign",
		"STAFF CORRIDOR\nTall works must not be brought through here. Doorways are standard height. Use the main arch.", "Too low for them. Good."],
	["NoteExhibition", Vector3(15.4, UPPER + 0.01, -34.2), 0.4, "Exhibition label",
		"\"Figures in Waiting\" - student plaster casts, Drawing II.\nTen works. One unlabelled.", ""],
	["NoteReyesDiary", Vector3(14.2, UPPER + 2.61, -45.6), 0.2, "Ms. Reyes's planner",
		"Mon: return portfolios.\nAnn - self-portrait: no face. Unfinished. Again.\n(Talk to her? She never stays after class. Or does she?)", "She stayed every night. Nobody noticed."],
	# Basement
	["NoteInspector", Vector3(3.6, LOWER + 0.01, -35.6), 0.0, "Fire inspector's report (copy)",
		"Origin: basement distribution board. Cause: faulty wiring, reported twice and not repaired.\nThe fire spread up the service shaft to the studio. Seven students were accounted for using the studio sign-in sheet.", "Accounted for. Using the sheet."],
	["NoteMaintenance", Vector3(-9.5, LOWER + 0.01, -38.2), 0.3, "Maintenance request",
		"Basement fuse board sparks when the studio lamps are on. Smells like burning. Please send someone before the evening classes.\n(Stamped: LOW PRIORITY)", ""],
	["NoteRollCall", Vector3(-2.0, LOWER + 1.21, -38.0), -0.2, "Roll call, night of the fire",
		"Checked against the studio sheet: 7 names. 7 found.\nAll students on the sheet accounted for.\nCase closed.", "Seven on the sheet. Seven found. Case closed."],
]


func _initialize() -> void:
	_build()
	var packed := PackedScene.new()
	var err := packed.pack(root_node)
	if err == OK:
		err = ResourceSaver.save(packed, SCHOOL_OUT)
	print("build_school: ", error_string(err))
	root_node.free()
	quit(0 if err == OK else 1)


## The night-of-the-fire sign-in list, one "Name . . . in 6:05 PM" line each.
func _sign_in_list(sep: String) -> String:
	var out := ""
	for i in VICTIMS.size():
		out += "    %s . . .%s%s\n" % [VICTIMS[i], sep, SIGN_IN_TIMES[i]]
	return out


## Optional paper notes lying around the school (Phase 5.4).
func _notes() -> void:
	var notes := Node3D.new()
	notes.name = "Notes"
	_add(root_node, notes)
	var paper := _mat("note", Color(0.85, 0.82, 0.72))
	for n in NOTES:
		var note := _solid(notes, n[0], Vector3(0.22, 0.01, 0.3), n[1], paper, INTERACTABLE, INSPECTABLE, false)
		note.rotation.y = n[2]
		(note.get_node("CollisionShape3D").shape as BoxShape3D).size = Vector3(0.4, 0.2, 0.45)
		_text(note, "Read", n[3], n[4], n[5])


func _box_room(parent: Node, name: String, min_c: Vector3, max_c: Vector3) -> void:
	_csg(parent, name, max_c - min_c, (min_c + max_c) / 2.0, CSGShape3D.OPERATION_SUBTRACTION, _mat("plaster", Color(0.58, 0.55, 0.5)))
	var floor_size := Vector3(max_c.x - min_c.x, 0.02, max_c.z - min_c.z)
	_mesh_box(parent.get_parent(), name + "Floor", floor_size, Vector3((min_c.x + max_c.x) / 2.0, min_c.y + 0.01, (min_c.z + max_c.z) / 2.0), _mat("floor", Color(0.3, 0.24, 0.19)))


func _doorway(parent: Node, name: String, center: Vector3, across_x: bool, width := 1.6) -> void:
	var size := Vector3(1.0, 2.4, width) if across_x else Vector3(width, 2.4, 1.0)
	_csg(parent, name, size, center, CSGShape3D.OPERATION_SUBTRACTION, _mat("plaster", Color()))


## A sloped walkway from `from` (x centre, floor y, z) to `to`, `width` wide. Its top surface passes through both.
func _ramp(parent: Node, name: String, from: Vector3, to: Vector3, width: float) -> void:
	var run := to - from
	var length := run.length()
	var angle := atan2(run.y, -run.z) # Rising toward -Z is a positive turn about X.
	var body := _solid(parent, name, Vector3(width, 0.3, length), (from + to) / 2.0, _mat("wood", Color()))
	body.rotation.x = angle
	body.position += body.transform.basis.y * -0.15


## A lamp `height` above a floor at `floor_y` (the slice helper assumes the floor is at y = 0).
func _lamp_at(parent: Node, name: String, pos: Vector3, floor_y: float, zone_radius: float, energy: float) -> void:
	_lamp(parent, name, Vector3(pos.x, pos.y - floor_y, pos.z), zone_radius, energy)
	(parent.get_node(name) as Node3D).position.y = pos.y


func _clue(parent: Node, name: String, pos: Vector3, size: Vector3, color: Color, id: StringName,
		prompt: String, title: String, body: String, thought: String, journal: String) -> Node:
	var c := _solid(parent, name, size, pos, _mat(String(id), color), INTERACTABLE, load("res://scripts/interaction/clue.gd"), false)
	(c.get_node("CollisionShape3D").shape as BoxShape3D).size = size.max(Vector3(0.4, 0.2, 0.4))
	_text(c, prompt, title, body, thought)
	c.set("clue_id", id)
	c.set("journal_text", journal)
	return c


func _door(name: String, size: Vector3, pos: Vector3, yaw: float, locked: bool, locked_prompt: String,
		key_flag := &"", key_message := "", open_flag := &"") -> Node:
	var d := _solid(root_node, name, size, pos, _mat("dark_wood", Color(0.22, 0.15, 0.1)),
		WORLD | INTERACTABLE, load("res://scripts/interaction/locked_door.gd"), false)
	d.rotation.y = yaw
	d.set("locked", locked)
	d.set("locked_prompt", locked_prompt)
	d.set("key_flag", key_flag)
	d.set("key_message", key_message)
	d.set("open_flag", open_flag)
	return d


func _checkpoint(parent: Node, name: String, id: StringName, pos: Vector3, size: Vector3, spawn: Vector3, yaw: float) -> void:
	var cp := _area(parent, name, "res://scripts/levels/room_checkpoint.gd", pos, size)
	cp.set("checkpoint_id", id)
	_marker(cp, "Spawn", spawn - pos, yaw)


func _threshold_at(parent: Node, name: String, pos: Vector3, yaw: float, lamp_path: String) -> void:
	_threshold(parent, name, pos, lamp_path)
	(parent.get_node(name) as Node3D).rotation.y = yaw


func _build() -> void:
	root_node = Node3D.new()
	root_node.name = "School"
	root_node.set_script(load(SCHOOL_SCRIPT))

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

	# --- Building shell: one solid block with every room cut out.
	var building := CSGCombiner3D.new()
	building.name = "Building"
	building.use_collision = true
	building.collision_layer = WORLD
	building.collision_mask = 0
	building.add_to_group("navigation_geometry", true)
	_add(nav, building)
	_csg(building, "Shell", Vector3(30, 16, 53), Vector3(2, 3, -20.5), CSGShape3D.OPERATION_UNION, _mat("exterior", Color(0.25, 0.23, 0.21)))
	_box_room(building, "EntranceHall", Vector3(-6, 0, -5), Vector3(6, 4, 5))
	_box_room(building, "Hallway", Vector3(-1.5, 0, -34), Vector3(1.5, 3, -5.6))
	_box_room(building, "Classroom", Vector3(-11.5, 0, -15.5), Vector3(-1.9, 3.5, -7))
	_box_room(building, "PlasterRoom", Vector3(-11.5, 0, -29), Vector3(-1.9, 4.2, -18))
	_box_room(building, "MainStudio", Vector3(1.9, 0, -17), Vector3(13.5, 4.2, -7))
	_box_room(building, "Stairwell", Vector3(1.9, LOWER, -33), Vector3(7.5, 9, -20))
	_box_room(building, "SculptureHall", Vector3(4.5, UPPER, -46), Vector3(16, 10.5, -33.5))
	_box_room(building, "Basement", Vector3(-10, LOWER, -46), Vector3(4.4, LOWER + 3.0, -33.5))
	_csg(building, "FrontDoorway", Vector3(1.8, 2.6, 1.0), Vector3(0, 1.3, 5.3), CSGShape3D.OPERATION_SUBTRACTION, _mat("plaster", Color()))
	_doorway(building, "HallToHallwayDoorway", Vector3(0, 1.2, -5.3), false)
	_doorway(building, "ClassroomDoorway", Vector3(-1.7, 1.2, -11), true)
	_doorway(building, "PlasterDoorway", Vector3(-1.7, 1.2, -23.5), true)
	_doorway(building, "StudioDoorway", Vector3(1.7, 1.2, -12), true)
	_doorway(building, "StairwellDoorway", Vector3(1.7, 1.2, -21.5), true, 2.0)
	_doorway(building, "SculptureDoorway", Vector3(6.05, UPPER + 1.2, -33.25), false, 2.4)
	_doorway(building, "BasementDoorway", Vector3(3.15, LOWER + 1.2, -33.25), false, 2.4)

	# --- Stairwell: ground landing, ramp down (west half) and ramp up (east half) with a divider between.
	var stairs := Node3D.new()
	stairs.name = "Stairs"
	_add(nav, stairs)
	_solid(stairs, "GroundLanding", Vector3(5.6, 0.3, 3.0), Vector3(4.7, -0.15, -21.5), _mat("wood", Color()))
	_ramp(stairs, "RampDown", Vector3(3.15, 0, -23), Vector3(3.15, LOWER, -32), 2.5)
	_ramp(stairs, "RampUp", Vector3(6.05, 0, -23), Vector3(6.05, UPPER, -32), 2.9)
	_solid(stairs, "UpperLanding", Vector3(2.9, 0.3, 1.0), Vector3(6.05, UPPER - 0.15, -32.5), _mat("wood", Color()))
	_solid(stairs, "Divider", Vector3(0.2, 10.0, 9.0), Vector3(4.5, 0.5, -27.5), _mat("plaster", Color()))

	var wood := _mat("wood", Color(0.36, 0.25, 0.17))
	var dark_wood := _mat("dark_wood", Color(0.22, 0.15, 0.1))
	var stone := _mat("stone", Color(0.45, 0.44, 0.42))

	# --- Entrance hall (as in the vertical slice, minus the portrait).
	var hall := Node3D.new()
	hall.name = "EntranceHallProps"
	_add(nav, hall)
	_door("FrontDoor", Vector3(1.8, 2.6, 0.15), Vector3(0, 1.3, 5.15), 0.0, true, "Locked")
	_solid(hall, "LedgerPodium", Vector3(0.6, 1.0, 0.5), Vector3(2.4, 0.5, 3.6), wood)
	var ledger := _solid(root_node, "Ledger", Vector3(0.45, 0.06, 0.32), Vector3(2.4, 1.03, 3.6), _mat("paper", Color(0.75, 0.7, 0.58)),
		INTERACTABLE, INSPECTABLE, false)
	_text(ledger, "Sign the ledger", "After-hours ledger",
		"Names and times in a dozen hands. The last page is the night of the fire, twelve years ago:\n\n" + _sign_in_list("  in ") +
		"\nThe page has never been turned. Under the last line, out of old habit, you write your own:\n    Mai Santos . . . in 9:41 PM",
		"Old habits. Nobody is here to check.")
	_solid(hall, "ReceptionDesk", Vector3(3.0, 1.0, 0.8), Vector3(-3.5, 0.5, 1.5), wood)
	_solid(hall, "BenchWest", Vector3(0.6, 0.45, 2.4), Vector3(-5.4, 0.225, -2.0), wood)
	_solid(hall, "BenchEast", Vector3(0.6, 0.45, 2.4), Vector3(5.4, 0.225, -2.0), wood)
	_solid(hall, "MemorialPlinth", Vector3(1.2, 1.2, 0.6), Vector3(3.5, 0.6, -4.4), stone)
	var memorial := _solid(root_node, "Memorial", Vector3(1.0, 0.7, 0.06), Vector3(3.5, 1.7, -4.67), _mat("brass", Color(0.45, 0.36, 0.18)),
		WORLD | INTERACTABLE, INSPECTABLE, false)
	_text(memorial, "Read the plaque", "Memorial plaque",
		"IN MEMORY OF THE SEVEN STUDENTS\nWHO WERE LOST IN THE STUDIO FIRE\n\n" + "\n".join(VICTIMS) + "\n\n\"Their work remains.\"",
		"Seven names. Why does it feel like one is missing?")
	# The names, readable on the plaque itself. The Seen ending adds an eighth in pencil.
	var names := Label3D.new()
	names.name = "Names"
	names.text = "IN MEMORY OF\n" + "\n".join(VICTIMS)
	names.font_size = 18
	names.pixel_size = 0.0022
	names.modulate = Color(0.95, 0.85, 0.55)
	names.position = Vector3(0, 0.02, 0.035)
	_add(memorial, names)
	_solid(hall, "Pillar1", Vector3(0.6, 4.0, 0.6), Vector3(-2.5, 2.0, -2.0), _mat("plaster", Color()))
	_solid(hall, "Pillar2", Vector3(0.6, 4.0, 0.6), Vector3(2.5, 2.0, -2.0), _mat("plaster", Color()))
	_solid(hall, "BustPlinth", Vector3(0.6, 1.0, 0.6), Vector3(4.9, 0.5, 0.6), stone)

	# --- Main studio: Ann's portrait on an easel in the middle, facing the door (tutorial statues below).
	var studio := Node3D.new()
	studio.name = "StudioProps"
	_add(nav, studio)
	_solid(studio, "PortraitEasel", Vector3(0.5, 1.1, 0.9), Vector3(9.2, 0.55, -12), wood)
	var portrait := _solid(root_node, "Portrait", Vector3(0.08, 1.0, 0.8), Vector3(9.0, 1.6, -12), _mat("canvas", Color(0.82, 0.78, 0.66)),
		WORLD | INTERACTABLE, INSPECTABLE, false)
	_text(portrait, "Draw on the portrait", "Unfinished portrait",
		"A girl's portrait, never finished: no eyes, no hands, only the outline of a face. Everything else in the studio is black with old smoke. The canvas is clean.\nThe pencil on the easel ledge is still sharp. Out of habit, you add a few lines to the jaw.",
		"She looks like she is waiting for someone to finish her.")
	for i in 4:
		_solid(studio, "Stool%d" % i, Vector3(0.4, 0.6, 0.4), Vector3(6.5 + (i % 2) * 5.0, 0.3, -9.0 - (i / 2) * 6.0), wood)
	_solid(studio, "Pedestal1", Vector3(0.8, 1.0, 0.8), Vector3(12.5, 0.5, -8.2), stone)
	_solid(studio, "Pedestal2", Vector3(0.8, 1.0, 0.8), Vector3(12.5, 0.5, -15.8), stone)
	_solid(studio, "SupplyShelf", Vector3(0.5, 2.0, 3.0), Vector3(13.2, 1.0, -12), wood)

	# --- Classroom (the slice's puzzle, turned to face the east door): teacher's desk at the west end,
	# plate in front of it, sketchbook and the plaster room key in the drawer.
	var classroom := Node3D.new()
	classroom.name = "ClassroomProps"
	_add(nav, classroom)
	for x in [-7.2, -4.8]:
		for z in [-8.6, -13.4]:
			_solid(classroom, "Desk%d%d" % [int(-x), int(-z)], Vector3(0.6, 0.75, 1.2), Vector3(x, 0.375, z), wood)
	var teacher_desk := _solid(classroom, "TeacherDesk", Vector3(1.8, 0.8, 0.8), Vector3(-10.3, 0.4, -11.2), dark_wood)
	teacher_desk.rotation.y = PI / 2.0 # Drawer side faces east, toward the door.
	_mesh_box(classroom, "Chalkboard", Vector3(0.05, 1.4, 4.0), Vector3(-11.45, 1.8, -11.2), _mat("chalkboard", Color(0.1, 0.16, 0.12)))
	_solid(classroom, "BurnedCabinet", Vector3(1.8, 2.0, 0.6), Vector3(-10.4, 1.0, -15.1), _mat("charred", Color(0.08, 0.07, 0.06)))
	var drawer: Node3D = load("res://scripts/interaction/drawer.gd").new()
	drawer.name = "Drawer"
	drawer.position = Vector3(0.45, 0.12, 0.1)
	drawer.set("open_offset", Vector3(0, 0, 0.5))
	_add(teacher_desk, drawer)
	_mesh_box(drawer, "Box", Vector3(0.6, 0.14, 0.6), Vector3.ZERO, _mat("drawer", Color(0.3, 0.2, 0.13)))
	var sketchbook := _clue(drawer, "Sketchbook", Vector3(-0.1, 0.1, 0.05), Vector3(0.3, 0.05, 0.22), Color(0.55, 0.12, 0.1), &"sketchbook",
		"Take the sketchbook", "Ann's sketchbook",
		"Page after page of the practice models, drawn from every side, every angle, at every hour. Then one page of eyes: her own, sketched and crossed out, again and again, until the paper tore.\n\nOn the last page, small:\n\"If I can't see myself, maybe someone else will.\"",
		"She drew them like they were alive.",
		"Ann's sketchbook, from the teacher's desk. She drew the statues like they were alive. (Ann's eyes)")
	(sketchbook.get_node("CollisionShape3D").shape as BoxShape3D).size = Vector3(0.3, 0.2, 0.4)
	var key := _solid(drawer, "PlasterKey", Vector3(0.12, 0.03, 0.06), Vector3(0.2, 0.09, -0.12), _mat("brass", Color()),
		INTERACTABLE, load("res://scripts/interaction/key_item.gd"), false)
	(key.get_node("CollisionShape3D").shape as BoxShape3D).size = Vector3(0.25, 0.2, 0.25)
	key.set("key_flag", &"plaster_key")
	key.set("interact_prompt", "Take the key")
	key.set("pickup_message", "A key tagged \"Plaster room\". You pocket it.")
	var plate: Area3D = load("res://scenes/pressure_plate.tscn").instantiate()
	plate.name = "Plate"
	plate.position = Vector3(-8.6, 0, -11.2)
	_add(classroom, plate)

	# --- Plaster room (Phase 4.3). A rolling ladder plank in the south-west corner climbs to the top shelf along
	# the west wall, where the class photo hangs in a frame; under the frame, chalk that only a photo shows.
	# A mirror-bound statue waits behind a partition in the north-east corner and wakes when Mai starts to
	# climb. Three mirrors stand on the floor, all facing away at first: turn them so one watches its route.
	var plaster := Node3D.new()
	plaster.name = "PlasterProps"
	_add(nav, plaster)
	_solid(plaster, "TopShelf", Vector3(1.5, 2.4, 3.5), Vector3(-10.75, 1.2, -25.75), wood)
	_ramp(plaster, "ShelfLadder", Vector3(-10.75, 0, -19.6), Vector3(-10.75, 2.4, -24.0), 1.2)
	_solid(plaster, "ShelfRailing", Vector3(0.08, 0.9, 3.5), Vector3(-9.98, 2.85, -25.75), wood, WORLD, null, false)
	_solid(plaster, "Partition", Vector3(3.1, 3.0, 0.2), Vector3(-3.45, 1.5, -26.6), _mat("plaster", Color()))
	_solid(plaster, "WorkTable", Vector3(2.0, 0.85, 1.0), Vector3(-6.0, 0.425, -19.2), wood)
	for i in 3:
		_solid(plaster, "CastPlinth%d" % i, Vector3(0.5, 1.1, 0.5), Vector3(-3.0, 0.55, -19.0 - i * 1.2), stone)
	var frame_mat := _mat("frame", Color(0.2, 0.14, 0.09))
	_mesh_box(plaster, "PhotoFrame", Vector3(0.05, 0.55, 0.7), Vector3(-11.47, 3.25, -26.2), frame_mat)
	_clue(root_node, "ClassPhoto", Vector3(-11.42, 3.25, -26.2), Vector3(0.03, 0.45, 0.6), Color(0.6, 0.58, 0.5), &"class_photo",
		"Take the photo", "Class photo",
		"The whole art class on the studio steps, everyone smiling at the camera. At the very edge, a girl turned half away, blurred, as if the shutter caught her leaving. Her hands are clasped around a pencil.\n\nThe caption names everyone. The last name is a thumb-smudge.",
		"Nobody even waited for her to smile.",
		"The class photo, from the top shelf in the plaster room. Ann is at the edge, hands on her sketchbook. (Ann's hands)")
	var chalk: Label3D = load("res://scripts/interaction/photo_secret.gd").new()
	chalk.name = "ChalkAnn"
	chalk.text = "Ann"
	chalk.font_size = 96
	chalk.modulate = Color(0.95, 0.95, 0.9)
	chalk.position = Vector3(-11.44, 2.78, -26.2)
	chalk.rotation.y = PI / 2.0 # Written on the west wall, facing east.
	chalk.set("reveal_flag", &"plaster_chalk")
	chalk.set("reveal_message", "In the photo, under the frame, someone wrote in chalk: Ann.")
	_add(root_node, chalk)
	var mirrors := Node3D.new()
	mirrors.name = "Mirrors"
	_add(root_node, mirrors)
	# Each faces a wall to start with (a mirror faces its local -Z).
	for m in [["MirrorSouth", Vector3(-8.0, 0, -21.0), PI], ["MirrorCentre", Vector3(-6.5, 0, -23.5), -PI / 2.0],
			["MirrorEast", Vector3(-3.6, 0, -22.6), PI]]:
		var mirror: Node3D = load("res://scenes/mirror.tscn").instantiate()
		mirror.name = m[0]
		mirror.position = m[1]
		mirror.rotation.y = m[2]
		_add(mirrors, mirror)

	# --- Sculpture hall (Phase 4.4, 2nd floor). A side corridor runs along the west wall from the stair landing;
	# its two doorways are normal height, so the tall figures can never come in (their navmesh is carved there
	# too, so they don't try). The rest of the hall is two bays joined by a tall arch with a gate, worked by a winch in the corridor.
	# The balcony along the north wall, reached by a ramp in the north bay, holds Ms. Reyes's letter.
	# Intended solution: wait at the corridor's south end until both figures crowd its south doorway, drop the
	# gate with the winch, then walk north through the corridor into the north bay and climb to the balcony.
	var sculpture := Node3D.new()
	sculpture.name = "SculptureProps"
	_add(nav, sculpture)
	var plaster_mat := _mat("plaster", Color())
	var wall_top := 10.5
	for seg in [[-33.5, -35.7], [-37.3, -42.2], [-43.8, -46.0]]:
		var a: float = seg[0]
		var b: float = seg[1]
		_solid(sculpture, "CorridorWall%d" % int(-a), Vector3(0.3, wall_top - UPPER, a - b), Vector3(7.3, (UPPER + wall_top) / 2.0, (a + b) / 2.0), plaster_mat)
	for z in [-36.5, -43.0]:
		_solid(sculpture, "CorridorLintel%d" % int(-z), Vector3(0.3, wall_top - UPPER - 2.4, 1.6), Vector3(7.3, (UPPER + 2.4 + wall_top) / 2.0, z), plaster_mat)
	_solid(sculpture, "CrossWallWest", Vector3(3.7, wall_top - UPPER, 0.3), Vector3(9.15, (UPPER + wall_top) / 2.0, -39.5), plaster_mat)
	_solid(sculpture, "CrossWallEast", Vector3(3.0, wall_top - UPPER, 0.3), Vector3(14.5, (UPPER + wall_top) / 2.0, -39.5), plaster_mat)
	_solid(sculpture, "ArchLintel", Vector3(2.0, wall_top - UPPER - 3.4, 0.3), Vector3(12.0, (UPPER + 3.4 + wall_top) / 2.0, -39.5), plaster_mat)
	# No-go for the tall figures: carve their navmesh at the corridor doorways.
	var carve_parent := sculpture.get_node("CorridorWall37") as Node3D
	for z in [-36.5, -43.0]:
		var ob := NavigationObstacle3D.new()
		ob.name = "NoTallFigures%d" % int(-z)
		ob.position = Vector3(7.3, UPPER, z) - carve_parent.position
		ob.vertices = PackedVector3Array([Vector3(-0.9, 0, -1.0), Vector3(0.9, 0, -1.0), Vector3(0.9, 0, 1.0), Vector3(-0.9, 0, 1.0)])
		ob.height = 3.0
		ob.affect_navigation_mesh = true
		ob.carve_navigation_mesh = true
		ob.avoidance_enabled = false
		_add(carve_parent, ob)
	_solid(sculpture, "Balcony", Vector3(8.0, 0.3, 1.4), Vector3(12.0, UPPER + 2.45, -45.3), wood)
	_solid(sculpture, "BalconyRailing", Vector3(5.8, 1.0, 0.08), Vector3(10.9, UPPER + 3.1, -44.62), wood)
	_ramp(sculpture, "BalconyStairs", Vector3(14.9, UPPER, -40.9), Vector3(14.9, UPPER + 2.6, -44.6), 1.8)
	_solid(sculpture, "Lectern", Vector3(0.6, 1.0, 0.5), Vector3(8.8, UPPER + 3.1, -45.4), wood)
	for i in 4:
		_solid(sculpture, "Plinth%d" % i, Vector3(0.9, 1.2, 0.9), Vector3(9.5 + (i % 2) * 4.0, UPPER + 0.6, -35.5 - (i / 2) * 7.5), stone)
	_clue(root_node, "TeachersLetter", Vector3(8.8, UPPER + 3.62, -45.4), Vector3(0.3, 0.02, 0.22), Color(0.85, 0.82, 0.72), &"teachers_letter",
		"Read the letter", "Ms. Reyes's letter",
		"A letter in Ms. Reyes's careful hand, dated the week after the fire. Never sent.\n\n\"Ann,\nI failed your portrait for having no face. I told you it was unfinished. I realise now that I never learned yours. Three years in my class, and I could not draw you from memory if I tried.\nI am sorry.\"\n\nFolded inside: a small student ID photo, burned at one corner. A quiet face, looking straight at you.",
		"Even her teacher forgot her face.",
		"Ms. Reyes's letter, from the sculpture hall balcony. She knew Ann's face had been forgotten. (Ann's face)")
	var arch: StaticBody3D = _solid(root_node, "ArchDoor", Vector3(2.0, 3.4, 0.15), Vector3(12.0, UPPER + 1.7, -39.5),
		_mat("dark_wood", Color()), WORLD | INTERACTABLE, load("res://scripts/interaction/door.gd"), false)
	arch.set("is_open", true)
	arch.set("slide", Vector3(0, 3.5, 0)) # A heavy gate that drops from the arch.
	arch.set("move_seconds", 0.8)
	arch.set("player_can_use", false)
	# Its winch is in the side corridor, by the south doorway: lure both figures to that doorway, then drop it.
	var winch: StaticBody3D = _solid(root_node, "GateWinch", Vector3(0.2, 0.5, 0.4), Vector3(4.65, UPPER + 1.2, -37.2), _mat("metal", Color()),
		INTERACTABLE, load("res://scripts/interaction/door_switch.gd"), false)
	(winch.get_node("CollisionShape3D").shape as BoxShape3D).size = Vector3(0.5, 0.7, 0.6)
	winch.set("door_path", NodePath("../ArchDoor"))

	# --- Basement storeroom (Phase 4.5): no light, and Mai's flashlight dies at the door, so only the camera
	# flash shows anything (and locks the two practice models). Three fuses lie in the dark; they show up only
	# in photos, then glint. Put all three in the fuse box by the door and the lights come on, all the way to
	# the stairs. The burned sign-in sheet is on the desk at the back.
	var basement := Node3D.new()
	basement.name = "BasementProps"
	_add(nav, basement)
	for c in [Vector3(-8.0, 0, -38.0), Vector3(-5.0, 0, -38.0), Vector3(-2.0, 0, -38.0),
			Vector3(-6.5, 0, -42.0), Vector3(-3.5, 0, -42.0), Vector3(0.5, 0, -42.0)]:
		_solid(basement, "Crate%d%d" % [int(-c.x * 10), int(-c.z)], Vector3(1.2, 1.2, 1.2), Vector3(c.x, LOWER + 0.6, c.z), wood)
	_solid(basement, "Desk", Vector3(1.6, 0.8, 0.8), Vector3(-5.0, LOWER + 0.4, -45.4), dark_wood)
	var fuse_box := _solid(root_node, "FuseBox", Vector3(0.3, 0.6, 0.5), Vector3(4.25, LOWER + 1.4, -37.0), _mat("metal", Color(0.3, 0.32, 0.3)),
		WORLD | INTERACTABLE, load("res://scripts/interaction/fuse_box.gd"), false)
	(fuse_box.get_node("CollisionShape3D").shape as BoxShape3D).size = Vector3(0.5, 0.8, 0.7)
	var fuses := Node3D.new()
	fuses.name = "Fuses"
	_add(root_node, fuses)
	for f in [["FuseA", &"fuse_a", Vector3(-9.3, LOWER + 0.05, -45.2)], ["FuseB", &"fuse_b", Vector3(-9.3, LOWER + 0.05, -34.3)],
			["FuseC", &"fuse_c", Vector3(1.2, LOWER + 0.05, -45.2)]]:
		var fuse := _solid(fuses, f[0], Vector3(0.14, 0.06, 0.06), f[2], _mat("fuse", Color(0.8, 0.7, 0.3), Color(1.0, 0.8, 0.3)),
			INTERACTABLE, load("res://scripts/interaction/fuse_pickup.gd"), false)
		(fuse.get_node("CollisionShape3D").shape as BoxShape3D).size = Vector3(0.4, 0.3, 0.4)
		fuse.set("fuse_flag", f[1])
	_clue(root_node, "SignInSheet", Vector3(-5.0, LOWER + 0.82, -45.4), Vector3(0.3, 0.02, 0.36), Color(0.35, 0.3, 0.24), &"sign_in_sheet",
		"Take the sign-in sheet", "Burned sign-in sheet",
		"The studio sign-in sheet from the night of the fire, scorched at the edges:\n\n" + _sign_in_list("  ") +
		"\nIn the margin, in a smaller hand, someone started to sign and stopped. Just a single letter:\n    A",
		"She was here. Nobody counted her.",
		"The burned sign-in sheet, from the basement. Every name but Ann's, and an \"A\" in the margin. (Ann's signature)")

	# --- Doors and gates in unlock order.
	var classroom_door := _door("ClassroomDoor", Vector3(1.6, 2.4, 0.12), Vector3(-1.7, 1.2, -11), PI / 2.0, true,
		"Locked from the inside?", &"", "", &"classroom_open")
	classroom_door.set("open_prompt", "Open")
	_door("PlasterDoor", Vector3(1.6, 2.4, 0.12), Vector3(-1.7, 1.2, -23.5), PI / 2.0, true,
		"Locked. A paper tag on the handle: \"Plaster room\".", &"plaster_key", "The plaster room key turns.", &"plaster_open")
	_door("StairGate", Vector3(2.9, 2.4, 0.12), Vector3(6.05, 1.35, -23.2), 0.0, true,
		"The stair gate is chained shut.", &"", "", &"stair_gate_open")
	_door("BasementDoor", Vector3(2.4, 2.4, 0.15), Vector3(3.15, LOWER + 1.2, -33.25), 0.0, true,
		"Locked. Something heavy is stacked behind it.", &"", "", &"basement_open")

	# --- Lamps: one in the hallway at every doorway (a safe threshold statues never cross), plus room lamps.
	var lamps := Node3D.new()
	lamps.name = "Lamps"
	_add(root_node, lamps)
	_lamp(lamps, "HallLampWest", Vector3(-3.5, 3.8, 0.0), 2.6, 2.2)
	_lamp(lamps, "HallLampEast", Vector3(3.5, 3.8, 2.5), 2.6, 2.2)
	_lamp(lamps, "HallwayLampSouth", Vector3(0, 2.8, -6.4), 1.2, 1.2)
	_lamp(lamps, "ClassroomDoorLamp", Vector3(-0.6, 2.8, -11), 1.2, 1.2)
	_lamp(lamps, "PlasterDoorLamp", Vector3(-0.6, 2.8, -23.5), 1.2, 1.2)
	_lamp(lamps, "StudioDoorLamp", Vector3(0.6, 2.8, -12), 1.2, 1.2)
	_lamp(lamps, "StairwellDoorLamp", Vector3(0.6, 2.8, -21.5), 1.2, 1.2)
	_lamp_at(lamps, "SculptureLandingLamp", Vector3(6.05, UPPER + 2.8, -32.4), UPPER, 1.2, 1.2)
	_lamp_at(lamps, "BasementLandingLamp", Vector3(3.15, LOWER + 2.8, -32.4), LOWER, 1.2, 1.2)
	_lamp(lamps, "ClassroomLampFront", Vector3(-4.0, 3.3, -11.0), 2.0, 1.8)
	_lamp(lamps, "ClassroomLampBack", Vector3(-8.0, 3.3, -14.0), 1.8, 1.6)
	_lamp(lamps, "StudioLamp", Vector3(7.5, 3.9, -12.0), 2.5, 2.0)
	_lamp(lamps, "PlasterLamp", Vector3(-6.5, 3.9, -21.0), 2.0, 1.6)
	_lamp_at(lamps, "SculptureLampSouth", Vector3(10.0, UPPER + 5.5, -37.0), UPPER, 2.5, 2.2)
	_lamp_at(lamps, "SculptureLampNorth", Vector3(9.0, UPPER + 5.5, -43.5), UPPER, 2.5, 2.2)
	# Basement lamps: off until the fuse box has all three fuses.
	for l in [["BasementLampEast", Vector3(0.5, LOWER + 2.8, -36.5), 2.5], ["BasementLampWest", Vector3(-6.0, LOWER + 2.8, -40.0), 2.8],
			["BasementLampDesk", Vector3(-5.0, LOWER + 2.8, -44.6), 1.6]]:
		_lamp_at(lamps, l[0], l[1], LOWER, l[2], 1.8)
		lamps.get_node(String(l[0]) + "/LightZone").set("enabled", false)
	var thresholds := Node3D.new()
	thresholds.name = "SafeThresholds"
	_add(root_node, thresholds)
	_threshold_at(thresholds, "HallDoorway", Vector3(0, 0, -5.3), 0.0, "../../Lamps/HallwayLampSouth/Light")
	_threshold_at(thresholds, "ClassroomDoorway", Vector3(-1.7, 0, -11), PI / 2.0, "../../Lamps/ClassroomDoorLamp/Light")
	_threshold_at(thresholds, "PlasterDoorway", Vector3(-1.7, 0, -23.5), PI / 2.0, "../../Lamps/PlasterDoorLamp/Light")
	_threshold_at(thresholds, "StudioDoorway", Vector3(1.7, 0, -12), PI / 2.0, "../../Lamps/StudioDoorLamp/Light")
	_threshold_at(thresholds, "StairwellDoorway", Vector3(1.7, 0, -21.5), PI / 2.0, "../../Lamps/StairwellDoorLamp/Light")
	_threshold_at(thresholds, "SculptureDoorway", Vector3(6.05, UPPER, -33.25), 0.0, "../../Lamps/SculptureLandingLamp/Light")
	_threshold_at(thresholds, "BasementDoorway", Vector3(3.15, LOWER, -33.25), 0.0, "../../Lamps/BasementLandingLamp/Light")
	# Plain doorways (no lamp): only stop statues taller than 2.4 m.
	var plain := Node3D.new()
	plain.name = "Doorways"
	_add(root_node, plain)
	for d in [["CorridorSouth", -36.5], ["CorridorNorth", -43.0]]:
		_threshold_at(plain, d[0], Vector3(7.3, UPPER, d[1]), PI / 2.0, "")
		plain.get_node(String(d[0])).set("safe", false)

	_notes()

	# --- Statues: the tutorial bust in the hall and the classroom's two practice models.
	var statue_scene: PackedScene = load("res://scenes/statue.tscn")
	var statues := Node3D.new()
	statues.name = "Statues"
	_add(root_node, statues)
	for data in [
			["TutorialBust", Vector3(4.9, 1.0, 0.6), PI / 2.0, &"entrance_hall", 1, true],
			["ClassroomPlate", Vector3(-8.6, 0, -11.2), -PI / 2.0, &"classroom", 0, false],
			["ClassroomCorner", Vector3(-10.5, 0, -8.2), -2.4, &"classroom", 0, false],
			# Main studio (4.2): two models facing the wall behind the easel, and the one that appears in the doorway.
			["StudioNorth", Vector3(11.2, 0, -9.8), -PI / 2.0, &"studio", 0, false],
			["StudioSouth", Vector3(11.2, 0, -14.2), -PI / 2.0, &"studio", 0, false],
			["DoorwayStatue", Vector3(3.2, 0, -10.4), PI / 2.0, &"studio", 0, false],
			# Plaster room (4.3): the mirror-bound statue behind the partition, a practice model by the top shelf.
			["PlasterMirrorBound", Vector3(-3.5, 0, -28.0), -PI / 2.0, &"plaster_room", 3, false],
			["PlasterModel", Vector3(-9.5, 0, -28.3), 0.0, &"plaster_room", 0, false],
			# Sculpture hall (4.4): two tall figures in the south bay.
			["TallSouth", Vector3(15.0, UPPER, -37.0), PI / 2.0, &"sculpture_hall", 2, false],
			["TallNorth", Vector3(11.0, UPPER, -37.0), PI / 2.0, &"sculpture_hall", 2, false],
			# Basement (4.5): two practice models in the dark.
			["BasementWest", Vector3(-8.5, LOWER, -40.0), PI / 2.0, &"basement", 0, false],
			["BasementEast", Vector3(-1.0, LOWER, -44.6), 0.0, &"basement", 0, false],
			# Studio finale (5.2): four practice models around the far side of the easel, hidden until Mai starts to
			# finish the portrait. They come round the easel toward her, so a look up from the canvas catches them.
			["FinaleNW", Vector3(12.2, 0, -9.7), -2.0, &"studio", 0, false],
			["FinaleSW", Vector3(12.2, 0, -14.3), -1.1, &"studio", 0, false],
			["FinaleNE", Vector3(12.9, 0, -7.6), 2.4, &"studio", 0, false],
			["FinaleSE", Vector3(12.9, 0, -16.4), 0.8, &"studio", 0, false]]:
		var s: Node3D = statue_scene.instantiate()
		s.name = data[0]
		s.position = data[1]
		s.rotation.y = data[2]
		s.set("room_id", data[3])
		s.set("kind", data[4])
		s.set("start_awake", data[5])
		_add(statues, s)

	# --- Triggers, checkpoints (one per room entrance, in the lit hallway) and map rooms.
	var triggers := Node3D.new()
	triggers.name = "Triggers"
	_add(root_node, triggers)
	_area(triggers, "ClassroomEntry", "res://scripts/levels/trigger_area.gd", Vector3(-3.0, 1, -11), Vector3(1.2, 2.0, 3.0))
	_area(triggers, "EaselArea", "res://scripts/levels/trigger_area.gd", Vector3(8.2, 1, -12), Vector3(2.0, 2.0, 3.0))
	_area(triggers, "StudioExit", "res://scripts/levels/trigger_area.gd", Vector3(0.4, 1, -12), Vector3(1.4, 2.0, 2.4))
	_area(triggers, "PlasterEntry", "res://scripts/levels/trigger_area.gd", Vector3(-3.0, 1, -23.5), Vector3(1.2, 2.0, 3.0))
	_area(triggers, "ClimbStart", "res://scripts/levels/trigger_area.gd", Vector3(-10.75, 1, -20.3), Vector3(1.4, 2.0, 1.2))
	_area(triggers, "SculptureEntry", "res://scripts/levels/trigger_area.gd", Vector3(5.9, UPPER + 1, -34.6), Vector3(2.4, 2.0, 1.0))
	_area(triggers, "BasementEntry", "res://scripts/levels/trigger_area.gd", Vector3(3.15, LOWER + 1, -34.4), Vector3(2.2, 2.0, 0.8))
	_area(triggers, "BasementExit", "res://scripts/levels/trigger_area.gd", Vector3(3.15, LOWER + 1, -31.4), Vector3(2.4, 2.0, 0.6))
	var checkpoints := Node3D.new()
	checkpoints.name = "Checkpoints"
	_add(root_node, checkpoints)
	_checkpoint(checkpoints, "EntranceHall", &"entrance_hall", Vector3(0, 1, -4.2), Vector3(2.0, 2.0, 0.8), Vector3(0, 0, -3.4), PI)
	_checkpoint(checkpoints, "Classroom", &"classroom", Vector3(-0.9, 1, -11), Vector3(0.8, 2.0, 2.4), Vector3(-0.3, 0, -11), PI / 2.0)
	_checkpoint(checkpoints, "PlasterRoom", &"plaster_room", Vector3(-0.9, 1, -23.5), Vector3(0.8, 2.0, 2.4), Vector3(-0.3, 0, -23.5), PI / 2.0)
	_checkpoint(checkpoints, "Studio", &"studio", Vector3(0.9, 1, -12), Vector3(0.8, 2.0, 2.4), Vector3(0.3, 0, -12), -PI / 2.0)
	_checkpoint(checkpoints, "SculptureHall", &"sculpture_hall", Vector3(6.05, UPPER + 1, -32.4), Vector3(2.6, 2.0, 0.8), Vector3(6.05, UPPER, -32.4), 0.0)
	_checkpoint(checkpoints, "Basement", &"basement", Vector3(3.15, LOWER + 1, -32.4), Vector3(2.2, 2.0, 0.8), Vector3(3.15, LOWER, -32.0), 0.0)
	var map := Node3D.new()
	map.name = "MapRooms"
	_add(root_node, map)
	for r in [["EntranceHall", &"entrance_hall", "Entrance hall", &"", Vector3(-6, 0, -5), Vector3(6, 3, 5)],
			["Hallway", &"hallway", "Hallway", &"", Vector3(-1.5, 0, -34), Vector3(1.5, 3, -5.6)],
			["Classroom", &"classroom", "Classroom 2-B", &"sketchbook", Vector3(-11.5, 0, -15.5), Vector3(-1.9, 3, -7)],
			["PlasterRoom", &"plaster_room", "Plaster room", &"class_photo", Vector3(-11.5, 0, -29), Vector3(-1.9, 3, -18)],
			["MainStudio", &"studio", "Main studio", &"", Vector3(1.9, 0, -17), Vector3(13.5, 3, -7)],
			["Stairwell", &"stairwell", "Stairs", &"", Vector3(1.9, LOWER, -33), Vector3(7.5, UPPER + 2, -20)],
			["SculptureHall", &"sculpture_hall", "Sculpture hall (2F)", &"teachers_letter", Vector3(4.5, UPPER, -46), Vector3(16, UPPER + 3, -33.5)],
			["Basement", &"basement", "Basement storeroom", &"sign_in_sheet", Vector3(-10, LOWER, -46), Vector3(4.4, LOWER + 3, -33.5)]]:
		var mn: Vector3 = r[4]
		var mx: Vector3 = r[5]
		var room := _area(map, r[0], "res://scripts/levels/map_room.gd", (mn + mx) / 2.0, mx - mn)
		room.set("room_id", r[1])
		room.set("display_name", r[2])
		room.set("clue_id", r[3])

	var player: Node3D = load("res://scenes/player.tscn").instantiate()
	player.name = "Player"
	player.position = Vector3(0, 0, 3.0)
	_add(root_node, player)
	var hud: Node = load("res://ui/hud.tscn").instantiate()
	hud.name = "HUD"
	_add(root_node, hud)
	hud.set("player_path", NodePath("../Player"))
