extends Node3D
## The whole school (Phase 4). Unlock order:
##   1. Ann's portrait in the main studio starts the story: Mai adds a few lines, the front door slams and
##      the classroom door unlocks. (The studio's tutorial statues come in Phase 4.2.)
##   2. Classroom: lure the statue off the plate; the desk drawer holds Ann's sketchbook (eyes) and the
##      plaster room key. Taking the sketchbook wakes both classroom statues.
##   3. The key opens the plaster room (class photo: hands). Finding the photo opens the stair gate up to
##      the sculpture hall.
##   4. The third clue (Ms. Reyes's letter: face) rings the fire bell once and swings the basement door open.
## Progress lives in GameState flags and clues, so a restart from a checkpoint replays the right state.

const CLASSROOM := &"classroom"
const FIRST_THREE: Array[StringName] = [&"sketchbook", &"class_photo", &"teachers_letter"]

@onready var player: Player = $Player
@onready var front_door: LockedDoor = $FrontDoor
@onready var classroom_door: LockedDoor = $ClassroomDoor
@onready var plaster_door: LockedDoor = $PlasterDoor
@onready var stair_gate: LockedDoor = $StairGate
@onready var basement_door: LockedDoor = $BasementDoor
@onready var portrait: Inspectable = $Portrait
@onready var plate: PressurePlate = $NavigationRegion3D/ClassroomProps/Plate
@onready var drawer: Drawer = $NavigationRegion3D/ClassroomProps/TeacherDesk/Drawer
@onready var plate_statue: Statue = $Statues/ClassroomPlate
@onready var corner_statue: Statue = $Statues/ClassroomCorner
@onready var classroom_entry: TriggerArea = $Triggers/ClassroomEntry

var _game_state: Node


func _ready() -> void:
	_game_state = get_node_or_null(^"/root/GameState")
	var has_sketchbook := _has_clue(&"sketchbook")
	Statue.set_room_cap(CLASSROOM, 2 if has_sketchbook else 1)

	if _game_state and _game_state.has_checkpoint_spawn:
		var spawn: Transform3D = _game_state.checkpoint_spawn
		player.global_position = spawn.origin
		player.rotation.y = spawn.basis.get_euler().y
	elif _game_state:
		_game_state.set_checkpoint(&"entrance_hall", player.global_transform)

	portrait.inspected.connect(_on_portrait_inspected)
	classroom_entry.triggered.connect(_on_classroom_entered)
	plate.pressed_changed.connect(_on_plate_changed)
	if _game_state:
		_game_state.clue_found.connect(_on_clue_found)
	for item in _drawer_items():
		_set_reachable(item, false)
	var sketchbook := drawer.get_node_or_null(^"Sketchbook") as Clue
	if sketchbook:
		sketchbook.taken.connect(_on_sketchbook_taken)

	# Replay progress after a restart. Doors with an open_flag reopen themselves.
	if _has_flag(&"story_started"):
		classroom_door.open(true)
		portrait.interact_prompt = "Look at the portrait"
	if has_sketchbook or _has_flag(&"drawer_open"):
		drawer.open(true)
		for item in _drawer_items():
			_set_reachable(item, true)
	if has_sketchbook:
		classroom_entry.enabled = false
		_wake_classroom.call_deferred()
	if _has_clue(&"class_photo"):
		stair_gate.open(true)
	if _has_all(FIRST_THREE):
		basement_door.open(true)


func _on_portrait_inspected() -> void:
	if _has_flag(&"story_started"):
		return
	if _game_state:
		_game_state.set_flag(&"story_started")
		_game_state.say("You add a few careful lines to the unfinished face.")
		_game_state.say("Far away, the front door slams shut.")
	front_door.locked = true
	front_door.slam()
	classroom_door.unlock()
	portrait.interact_prompt = "Look at the portrait"


func _on_classroom_entered() -> void:
	if _has_clue(&"sketchbook"):
		return
	plate_statue.wake()
	if _game_state:
		_game_state.say("Plaster scrapes on wood, somewhere near the teacher's desk.")


func _on_plate_changed(pressed: bool) -> void:
	if pressed or drawer.is_open:
		return
	drawer.open()
	for item in _drawer_items():
		_set_reachable(item, true)
	if _game_state:
		_game_state.set_flag(&"drawer_open")
		_game_state.say("Click. A drawer in the teacher's desk slides open.")


func _on_sketchbook_taken(_clue_id: StringName) -> void:
	_wake_classroom()
	if _game_state:
		_game_state.say("Both statues are awake. Get back to the lit hallway.", 5.0)


func _wake_classroom() -> void:
	Statue.set_room_cap(CLASSROOM, 2)
	plate_statue.wake()
	corner_statue.wake()


func _on_clue_found(clue_id: StringName) -> void:
	if clue_id == &"class_photo" and stair_gate.locked:
		stair_gate.open()
		_game_state.say("Out in the stairwell, a chain rattles loose. The stair gate is open.", 4.0)
	if clue_id in FIRST_THREE and _has_all(FIRST_THREE) and basement_door.locked:
		var audio := get_node_or_null(^"/root/AudioManager")
		if audio:
			audio.play_sfx(PlaceholderSfx.get_sound(&"bell"))
		basement_door.open()
		_game_state.set_flag(&"fire_bell_rang")
		_game_state.say("The fire bell rings once. Somewhere below, a heavy door swings open.", 5.0)


func _drawer_items() -> Array[CollisionObject3D]:
	var items: Array[CollisionObject3D] = []
	for name in [^"Sketchbook", ^"PlasterKey"]:
		var n := drawer.get_node_or_null(name) as CollisionObject3D
		if n:
			items.append(n)
	return items


func _set_reachable(item: CollisionObject3D, reachable: bool) -> void:
	item.collision_layer = 8 if reachable else 0


func _has_all(ids: Array[StringName]) -> bool:
	for id in ids:
		if not _has_clue(id):
			return false
	return true


func _has_clue(id: StringName) -> bool:
	return _game_state != null and _game_state.has_clue(id)


func _has_flag(flag: StringName) -> bool:
	return _game_state != null and _game_state.has_flag(flag)
