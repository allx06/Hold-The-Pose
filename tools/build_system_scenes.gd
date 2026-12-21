extends SceneTree
## Generates the drop-in scenes for the Phase 3 systems, so level designers can place them in rooms:
##   scenes/door.tscn, scenes/pressure_plate.tscn, scenes/mirror.tscn, scenes/doorway.tscn,
##   scenes/room_checkpoint.tscn, scenes/trigger_area.tscn, scenes/map_room.tscn
## Run: Godot_v4.8-stable_win64_console.exe --headless --path . --script res://tools/build_system_scenes.gd
## (It overwrites those scenes; after hand-editing one in the editor, stop regenerating it.)

const WORLD := 4
const INTERACTABLE := 8

var _ok := true


func _initialize() -> void:
	_save(_door(), "res://scenes/door.tscn")
	_save(_plate(), "res://scenes/pressure_plate.tscn")
	_save(_mirror(), "res://scenes/mirror.tscn")
	_save(_doorway(), "res://scenes/doorway.tscn")
	_save(_checkpoint(), "res://scenes/room_checkpoint.tscn")
	_save(_area("TriggerArea", "res://scripts/levels/trigger_area.gd", Vector3(2, 2, 2), Vector3(0, 1, 0)), "res://scenes/trigger_area.tscn")
	_save(_area("MapRoom", "res://scripts/levels/map_room.gd", Vector3(8, 3, 8), Vector3(0, 1.5, 0)), "res://scenes/map_room.tscn")
	quit(0 if _ok else 1)


func _save(root: Node, path: String) -> void:
	_own(root, root)
	var packed := PackedScene.new()
	var err := packed.pack(root)
	if err == OK:
		err = ResourceSaver.save(packed, path)
	print("%s: %s" % [path, error_string(err)])
	_ok = _ok and err == OK
	root.free()


func _own(node: Node, root: Node) -> void:
	for child in node.get_children():
		child.owner = root
		_own(child, root)


func _mat(color: Color, metallic := 0.0, rough := 0.95) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.metallic = metallic
	m.roughness = rough
	return m


func _box_mesh(name: String, size: Vector3, pos: Vector3, mat: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = name
	var bm := BoxMesh.new()
	bm.size = size
	bm.material = mat
	mi.mesh = bm
	mi.position = pos
	return mi


func _box_shape(size: Vector3, pos: Vector3) -> CollisionShape3D:
	var cs := CollisionShape3D.new()
	cs.name = "CollisionShape3D"
	var b := BoxShape3D.new()
	b.size = size
	cs.shape = b
	cs.position = pos
	return cs


## 1.6 x 2.4 m door, origin at the floor in the middle of the doorway. Slides 1.7 m along +X to open.
func _door() -> Node:
	var d: StaticBody3D = load("res://scripts/interaction/door.gd").new()
	d.name = "Door"
	d.collision_layer = WORLD | INTERACTABLE
	d.collision_mask = 0
	d.add_child(_box_mesh("Mesh", Vector3(1.6, 2.4, 0.12), Vector3(0, 1.2, 0), _mat(Color(0.28, 0.19, 0.12))))
	d.add_child(_box_mesh("Handle", Vector3(0.12, 0.05, 0.2), Vector3(0.6, 1.0, 0), _mat(Color(0.5, 0.45, 0.3), 0.6, 0.4)))
	d.add_child(_box_shape(Vector3(1.6, 2.4, 0.12), Vector3(0, 1.2, 0)))
	return d


func _plate() -> Node:
	var p: Area3D = load("res://scripts/interaction/pressure_plate.gd").new()
	p.name = "PressurePlate"
	p.add_child(_box_shape(Vector3(1.2, 0.6, 1.2), Vector3(0, 0.3, 0)))
	p.add_child(_box_mesh("PlateMesh", Vector3(1.1, 0.03, 1.1), Vector3(0, 0.015, 0), _mat(Color(0.35, 0.33, 0.3))))
	return p


## Mirror on a stand, facing -Z, origin on the floor.
func _mirror() -> Node:
	var m: StaticBody3D = load("res://scripts/interaction/mirror.gd").new()
	m.name = "Mirror"
	m.collision_layer = WORLD | INTERACTABLE
	m.collision_mask = 0
	var wood := _mat(Color(0.3, 0.21, 0.13))
	m.add_child(_box_mesh("Post", Vector3(0.1, 0.6, 0.1), Vector3(0, 0.3, 0), wood))
	m.add_child(_box_mesh("Foot", Vector3(0.6, 0.05, 0.4), Vector3(0, 0.025, 0), wood))
	m.add_child(_box_mesh("Frame", Vector3(0.9, 1.4, 0.06), Vector3(0, 1.3, 0.01), wood))
	m.add_child(_box_mesh("Glass", Vector3(0.8, 1.3, 0.02), Vector3(0, 1.3, -0.03), _mat(Color(0.7, 0.8, 0.85), 1.0, 0.05)))
	m.add_child(_box_shape(Vector3(0.9, 1.4, 0.1), Vector3(0, 1.3, 0)))
	return m


## A doorway marker (1.8 x 2.4 x 1.4). Plain by default: stops only statues taller than 2.4 m.
## Turn `safe` on and set `lamp_path` for a lit doorway no statue crosses.
func _doorway() -> Node:
	var t: Area3D = load("res://scripts/statue/safe_threshold.gd").new()
	t.name = "Doorway"
	t.set("safe", false)
	t.add_child(_box_shape(Vector3(1.8, 2.4, 1.4), Vector3(0, 1.2, 0)))
	return t


func _checkpoint() -> Node:
	var c := _area("RoomCheckpoint", "res://scripts/levels/room_checkpoint.gd", Vector3(2.4, 2, 0.8), Vector3(0, 1, 0))
	var spawn := Marker3D.new()
	spawn.name = "Spawn"
	spawn.position = Vector3(0, 0, -0.6)
	c.add_child(spawn)
	return c


func _area(name: String, script_path: String, size: Vector3, offset: Vector3) -> Area3D:
	var a: Area3D = load(script_path).new()
	a.name = name
	a.add_child(_box_shape(size, offset))
	return a
