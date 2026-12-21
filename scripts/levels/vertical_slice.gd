extends Node3D
## Story flow of the vertical slice (Phase 2):
##   1. Ann's portrait in the entrance hall starts the story: Mai adds a few lines, the front door slams,
##      and the classroom door unlocks.
##   2. Entering the classroom wakes the practice model standing on the plate under the teacher's desk
##      (hunter cap 1).
##   3. Luring it off the plate opens the drawer with Ann's sketchbook.
##   4. Taking the sketchbook wakes both statues and lifts the cap to 2. Escape to the lit hallway.
## Progress lives in GameState flags and clues, so a restart from a checkpoint replays the right state.

const CLASSROOM := &"classroom"

@onready var player: Player = $Player
@onready var front_door: LockedDoor = $FrontDoor
@onready var classroom_door: LockedDoor = $ClassroomDoor
@onready var portrait: Inspectable = $Portrait
@onready var plate: PressurePlate = $NavigationRegion3D/ClassroomProps/Plate
@onready var drawer: Drawer = $NavigationRegion3D/ClassroomProps/TeacherDesk/Drawer
@onready var plate_statue: Statue = $Statues/StatueWest
@onready var other_statue: Statue = $Statues/StatueEast
@onready var classroom_entry: TriggerArea = $Triggers/ClassroomEntry
@onready var slice_end: TriggerArea = $Triggers/SliceEnd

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
	slice_end.triggered.connect(_on_slice_end)
	var sketchbook := drawer.get_node_or_null(^"Sketchbook") as Clue
	if sketchbook:
		sketchbook.taken.connect(_on_sketchbook_taken)
		_set_clue_reachable(sketchbook, false)

	if _has_flag(&"story_started"):
		classroom_door.open()
		portrait.interact_prompt = "Look at the portrait"
	if has_sketchbook:
		drawer.open(true)
		classroom_entry.enabled = false
		_wake_classroom.call_deferred()


func _on_portrait_inspected() -> void:
	if _has_flag(&"story_started"):
		return
	if _game_state:
		_game_state.set_flag(&"story_started")
		_game_state.say("You add a few careful lines to the unfinished face.")
		_game_state.say("Somewhere behind you, the front door slams shut.")
	front_door.locked = true
	front_door.slam()
	classroom_door.unlock()
	portrait.interact_prompt = "Look at the portrait"


func _on_classroom_entered() -> void:
	if _has_clue(&"sketchbook"):
		return
	plate_statue.wake()
	if _game_state:
		_game_state.say("Plaster scrapes on wood, somewhere behind the teacher's desk.")


func _on_plate_changed(pressed: bool) -> void:
	if pressed or drawer.is_open:
		return
	drawer.open()
	var sketchbook := drawer.get_node_or_null(^"Sketchbook") as Clue
	if sketchbook:
		_set_clue_reachable(sketchbook, true)
	if _game_state:
		_game_state.say("Click. A drawer in the teacher's desk slides open.")


func _on_sketchbook_taken(_clue_id: StringName) -> void:
	_wake_classroom()
	if _game_state:
		_game_state.say("Both statues are awake. Get back to the lit hallway.", 5.0)


func _wake_classroom() -> void:
	Statue.set_room_cap(CLASSROOM, 2)
	plate_statue.wake()
	other_statue.wake()


func _on_slice_end() -> void:
	if not _has_clue(&"sketchbook"):
		slice_end.fired = false # Not done yet; trigger again later.
		return
	if _game_state:
		_game_state.set_flag(&"slice_complete")
	get_tree().call_group(&"hud", &"show_end_panel",
		"You escaped with Ann's sketchbook.\nEnd of the vertical slice.")


func _set_clue_reachable(clue: Clue, reachable: bool) -> void:
	clue.collision_layer = 8 if reachable else 0


func _has_clue(id: StringName) -> bool:
	return _game_state != null and _game_state.has_clue(id)


func _has_flag(flag: StringName) -> bool:
	return _game_state != null and _game_state.has_flag(flag)
