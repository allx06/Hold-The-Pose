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
const ALL_FOUR: Array[StringName] = [&"sketchbook", &"class_photo", &"teachers_letter", &"sign_in_sheet"]
const SPARE_FILM := 3
const STUDIO := &"studio"
const PLASTER := &"plaster_room"
const EASEL_SPOT := Vector3(8.1, 0, -12)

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
@onready var studio_north: Statue = $Statues/StudioNorth
@onready var studio_south: Statue = $Statues/StudioSouth
@onready var doorway_statue: Statue = $Statues/DoorwayStatue
@onready var easel_area: TriggerArea = $Triggers/EaselArea
@onready var studio_exit: TriggerArea = $Triggers/StudioExit
@onready var plaster_mirror_bound: Statue = $Statues/PlasterMirrorBound
@onready var plaster_model: Statue = $Statues/PlasterModel
@onready var plaster_entry: TriggerArea = $Triggers/PlasterEntry
@onready var climb_start: TriggerArea = $Triggers/ClimbStart
@onready var tall_south: Statue = $Statues/TallSouth
@onready var tall_north: Statue = $Statues/TallNorth
@onready var sculpture_entry: TriggerArea = $Triggers/SculptureEntry
@onready var basement_west: Statue = $Statues/BasementWest
@onready var basement_east: Statue = $Statues/BasementEast
@onready var basement_entry: TriggerArea = $Triggers/BasementEntry
@onready var basement_exit: TriggerArea = $Triggers/BasementExit
@onready var fuse_box: FuseBox = $FuseBox
@onready var sign_in_sheet: Clue = $SignInSheet
var _spare_film_loaded := false

var _game_state: Node
## The doorway moment (4.2): 0 = not armed, 1 = waiting for Mai to look away from the doorway,
## 2 = the statue is out, 3 = done.
var doorway_stage := 0
var _doorway_layer := 0


func _ready() -> void:
	_game_state = get_node_or_null(^"/root/GameState")
	var has_sketchbook := _has_clue(&"sketchbook")
	Statue.set_room_cap(CLASSROOM, 2 if has_sketchbook else 1)
	Statue.set_room_cap(STUDIO, 1)
	Statue.set_room_cap(PLASTER, 2)
	Statue.set_room_cap(&"basement", 2)

	if _game_state and _game_state.has_checkpoint_spawn:
		var spawn: Transform3D = _game_state.checkpoint_spawn
		player.global_position = spawn.origin
		player.rotation.y = spawn.basis.get_euler().y
	elif _game_state:
		_game_state.set_checkpoint(&"entrance_hall", player.global_transform)

	portrait.inspected.connect(_on_portrait_inspected)
	classroom_entry.triggered.connect(_on_classroom_entered)
	easel_area.triggered.connect(_on_easel_reached)
	easel_area.one_shot = false
	studio_exit.triggered.connect(_on_studio_left)
	studio_exit.one_shot = false
	plaster_entry.triggered.connect(_on_plaster_entered)
	climb_start.triggered.connect(_on_climb_started)
	sculpture_entry.triggered.connect(_on_sculpture_entered)
	basement_entry.one_shot = false
	basement_entry.triggered.connect(_on_basement_entered)
	basement_exit.one_shot = false
	basement_exit.triggered.connect(_on_basement_left)
	fuse_box.powered.connect(_on_basement_powered)
	_doorway_layer = doorway_statue.collision_layer
	_hide_doorway_statue()
	_hide_finale_statues()
	Statue.eyes_on_canvas = false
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
		_face_easel(studio_north)
		_face_easel(studio_south)
		if _has_flag(&"studio_tutorial_done"):
			_show_doorway_statue()
			doorway_stage = 3
	if has_sketchbook or _has_flag(&"drawer_open"):
		drawer.open(true)
		for item in _drawer_items():
			_set_reachable(item, true)
	if has_sketchbook:
		classroom_entry.enabled = false
		_wake_classroom.call_deferred()
	if _has_flag(&"plaster_climbed") and not _has_clue(&"class_photo"):
		_wake_plaster.call_deferred(true)
	elif _has_flag(&"plaster_entered") and not _has_clue(&"class_photo"):
		_wake_plaster.call_deferred(false)
	if _has_clue(&"class_photo"):
		stair_gate.open(true)
	if _has_flag(&"sculpture_entered") and not _has_clue(&"teachers_letter"):
		_wake_sculpture.call_deferred()
	if sign_in_sheet:
		_set_reachable(sign_in_sheet, _has_flag(&"basement_power"))
	if _has_flag(&"basement_power"):
		_set_basement_lights(true)
	if _has_flag(&"basement_entered") and not _has_clue(&"sign_in_sheet"):
		_wake_basement.call_deferred()
	if _has_all(ALL_FOUR):
		portrait.interact_prompt = "Finish the portrait"
	if _has_flag(&"finale_started"):
		_start_finale.call_deferred()
	if _has_all(FIRST_THREE):
		basement_door.open(true)


func _on_portrait_inspected() -> void:
	if _has_all(ALL_FOUR):
		_start_finale()
		return
	if _has_flag(&"story_started"):
		return
	if _game_state:
		_game_state.set_flag(&"story_started")
		_game_state.say("You add a few careful lines to the unfinished face.")
		_game_state.say("Far away, the front door slams shut.")
		_game_state.say("The pencil marks glow faintly. They want me to finish it. But I don't know who she is.", 5.0)
	front_door.locked = true
	front_door.slam()
	classroom_door.unlock()
	portrait.interact_prompt = "Look at the portrait"
	# While Mai draws, the two models behind the easel turn to face her.
	_face_easel(studio_north)
	_face_easel(studio_south)
	doorway_stage = 1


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
	if clue_id in ALL_FOUR and _has_all(ALL_FOUR):
		portrait.interact_prompt = "Finish the portrait"
		_game_state.say("Eyes, hands, face, and her name. The portrait in the studio is waiting.", 5.0)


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


# --- Main studio tutorial (4.2) ---------------------------------------------------------------------------

func _process(_delta: float) -> void:
	if doorway_stage == 1 and not _player_sees(doorway_statue.global_position + Vector3(0, 1.2, 0)):
		_doorway_appears()


## Back at the easel after a restart in the middle of the tutorial: the doorway moment plays again.
func _on_easel_reached() -> void:
	if _has_flag(&"story_started") and doorway_stage == 0:
		doorway_stage = 1


func _doorway_appears() -> void:
	doorway_stage = 2
	_show_doorway_statue()
	var face := player.global_position - doorway_statue.global_position
	doorway_statue.rotation.y = atan2(-face.x, -face.z)
	doorway_statue.wake()
	if _game_state:
		_game_state.say("Plaster scrapes behind you, by the door.", 3.0)
		_game_state.say("Look at it. A glance makes it hold its pose for a few seconds.", 5.0)


func _on_studio_left() -> void:
	if doorway_stage != 2:
		return
	doorway_stage = 3
	doorway_statue.sleep()
	studio_north.sleep()
	studio_south.sleep()
	if _game_state:
		_game_state.set_flag(&"studio_tutorial_done")
		_game_state.say("It never follows past the hallway lamps.", 4.0)


func _hide_doorway_statue() -> void:
	doorway_statue.visible = false
	doorway_statue.collision_layer = 0
	doorway_statue.process_mode = Node.PROCESS_MODE_DISABLED


func _show_doorway_statue() -> void:
	doorway_statue.visible = true
	doorway_statue.collision_layer = _doorway_layer
	doorway_statue.process_mode = Node.PROCESS_MODE_INHERIT


func _face_easel(statue: Statue) -> void:
	var face := EASEL_SPOT - statue.global_position
	statue.rotation.y = atan2(-face.x, -face.z)


func _player_sees(point: Vector3) -> bool:
	var cam := player.get_camera()
	return cam != null and not cam.is_position_behind(point) and cam.is_position_in_frustum(point)


# --- Plaster room (4.3) -------------------------------------------------------------------------------------

## The practice model wakes when Mai walks in.
func _on_plaster_entered() -> void:
	if _has_clue(&"class_photo"):
		return
	if _game_state:
		_game_state.set_flag(&"plaster_entered")
	plaster_model.wake()


## The mirror-bound statue wakes when Mai starts up the shelf ladder.
func _on_climb_started() -> void:
	if _has_clue(&"class_photo") or plaster_mirror_bound.is_awake():
		return
	if _game_state:
		_game_state.set_flag(&"plaster_climbed")
		_game_state.say("Behind the partition, plaster grinds on stone. Your own eyes won't hold that one.", 5.0)
	plaster_mirror_bound.wake()


func _wake_plaster(climbed: bool) -> void:
	plaster_model.wake()
	if climbed:
		plaster_mirror_bound.wake()


# --- Sculpture hall (4.4) -----------------------------------------------------------------------------------

## Both tall figures wake when Mai steps into the side corridor.
func _on_sculpture_entered() -> void:
	if _has_clue(&"teachers_letter"):
		return
	if _game_state and not _has_flag(&"sculpture_entered"):
		_game_state.set_flag(&"sculpture_entered")
		_game_state.say("Two figures, taller than any door. The side corridor is too low for them.", 5.0)
	_wake_sculpture()


func _wake_sculpture() -> void:
	tall_south.wake()
	tall_north.wake()


# --- Basement (4.5) -----------------------------------------------------------------------------------------

func _on_basement_entered() -> void:
	if _has_flag(&"basement_power"):
		return
	if not _spare_film_loaded and _game_state:
		# The dark room eats film (fuses and models both need the flash), so each trip down starts with a spare roll.
		_spare_film_loaded = true
		_game_state.add_shots(SPARE_FILM)
		_game_state.say("You load the spare roll of film. +%d shots." % SPARE_FILM, 3.0)
	player.get_flashlight().set_dead(true)
	if _game_state and not _has_flag(&"basement_entered"):
		_game_state.set_flag(&"basement_entered")
		_game_state.say("Your flashlight sputters out. Down here, only the camera's flash shows anything.", 5.0)
	if not _has_clue(&"sign_in_sheet"):
		_wake_basement()


func _on_basement_left() -> void:
	player.get_flashlight().set_dead(false)
	if _has_clue(&"sign_in_sheet") and _game_state and not _has_flag(&"thought_eighth_name"):
		_game_state.set_flag(&"thought_eighth_name")
		_game_state.say("Seven names on the plaque upstairs. There should be eight.", 5.0)
		var memorial := get_node_or_null(^"Memorial")
		if memorial:
			memorial.set("thought", "There should be eight.")


func _wake_basement() -> void:
	basement_west.wake()
	basement_east.wake()


func _on_basement_powered() -> void:
	_set_basement_lights(true)
	player.get_flashlight().set_dead(false)
	if _game_state:
		_game_state.say("The last fuse clicks in. The lights stutter on, all the way up the stairs.", 5.0)


func _set_basement_lights(on: bool) -> void:
	for name in [^"Lamps/BasementLampEast/LightZone", ^"Lamps/BasementLampWest/LightZone", ^"Lamps/BasementLampDesk/LightZone"]:
		var zone := get_node_or_null(name) as LightZone
		if zone:
			zone.enabled = on
	if sign_in_sheet and is_instance_valid(sign_in_sheet):
		_set_reachable(sign_in_sheet, on)


# --- Main studio finale (4.6, 5.2, 5.3) ---------------------------------------------------------------------

const PART_FLAGS: Array[StringName] = [&"portrait_eyes", &"portrait_hands", &"portrait_face"]
const PART_THOUGHTS := ["There you are.", "Hands that never stopped drawing.", "Ann. I see you."]
## The models' speed as the portrait comes alive: before any part, after eyes, after hands, after face.
const FINALE_SPEEDS := [0.55, 0.45, 0.38, 0.3]
## Seconds of quiet at the easel before the models start to move.
const FINALE_GRACE := 3.0
const FINALE_STATUES := [^"Statues/FinaleNW", ^"Statues/FinaleSW", ^"Statues/FinaleNE", ^"Statues/FinaleSE"]
const PORTRAIT_LOOK := Vector3(9.0, 1.55, -12.0)

var drawing: DrawingMinigame
var finale_running := false
var ending := "" ## "", "seen" or "lifeless"


func _finale_statues() -> Array[Statue]:
	var out: Array[Statue] = []
	for p in FINALE_STATUES:
		var s := get_node_or_null(p) as Statue
		if s:
			out.append(s)
	return out


func _hide_finale_statues() -> void:
	for s in _finale_statues():
		s.visible = false
		s.collision_layer = 0
		s.process_mode = Node.PROCESS_MODE_DISABLED


func _parts_done() -> int:
	var n := 0
	for f in PART_FLAGS:
		if _has_flag(f):
			n += 1
	return n


## With the eyes, hands, face and signature all found, Mai sits at the easel to finish Ann's portrait.
## Four models circle the easel; she draws with her eyes on the canvas and looks up to hold them.
func _start_finale() -> void:
	if finale_running or ending != "":
		return
	finale_running = true
	if _game_state:
		_game_state.set_flag(&"finale_ready")
		_game_state.set_flag(&"finale_started")
	# The tutorial statues give way to the four finale models.
	for s in [studio_north, studio_south, doorway_statue]:
		s.visible = false
		s.collision_layer = 0
		s.process_mode = Node.PROCESS_MODE_DISABLED
	Statue.set_room_cap(STUDIO, 4)
	_light_studio()
	for s in _finale_statues():
		s.visible = true
		s.collision_layer = 2
		s.process_mode = Node.PROCESS_MODE_INHERIT
	_wake_finale_later()
	_apply_portrait_progress()
	# Mai at the easel, eyes on the canvas.
	player.global_position = EASEL_SPOT
	player.velocity = Vector3.ZERO
	_face_portrait()
	player.set_physics_process(false)
	player.set_process_unhandled_input(false)
	Statue.eyes_on_canvas = true
	drawing = DrawingMinigame.new()
	drawing.name = "Drawing"
	add_child(drawing)
	drawing.start_at(_parts_done())
	drawing.part_finished.connect(_on_part_finished)
	drawing.look_up_changed.connect(_on_look_up_changed)
	drawing.signed.connect(_on_signed)
	if _game_state and _parts_done() == 0:
		_game_state.say("Four of them. Draw, and look up when you hear them.", 4.0)


func _face_portrait() -> void:
	var cam := player.get_camera()
	var d := PORTRAIT_LOOK - cam.global_position
	player.rotation.y = atan2(-d.x, -d.z)
	player.get_node(^"Head").rotation.x = atan2(d.y, Vector2(d.x, d.z).length())


func _on_look_up_changed(up: bool) -> void:
	Statue.eyes_on_canvas = not up
	player.set_process_unhandled_input(up)
	if not up:
		_face_portrait()


func _on_part_finished(index: int) -> void:
	if _game_state:
		_game_state.set_flag(PART_FLAGS[index])
		_game_state.say(PART_THOUGHTS[index], 3.0)
	var audio := get_node_or_null(^"/root/AudioManager")
	if audio:
		audio.play_sfx(PlaceholderSfx.get_sound(&"chime"), -4.0)
	_apply_portrait_progress()


## The portrait warms up with every part, and the models slow down.
func _apply_portrait_progress() -> void:
	var done := _parts_done()
	for s in _finale_statues():
		s.speed_scale = FINALE_SPEEDS[done]
	var mesh := portrait.get_node_or_null(^"Mesh") as MeshInstance3D
	if mesh == null:
		for c in portrait.get_children():
			if c is MeshInstance3D:
				mesh = c
	if mesh:
		var m := StandardMaterial3D.new()
		m.albedo_color = Color(0.82, 0.78, 0.66).lerp(Color(0.95, 0.72, 0.55), done / 3.0)
		m.emission_enabled = done > 0
		m.emission = Color(1.0, 0.75, 0.5)
		m.emission_energy_multiplier = 0.15 * done
		mesh.material_override = m
	var label := portrait.get_node_or_null(^"Drawn") as Label3D
	if label == null and done > 0:
		label = Label3D.new()
		label.name = "Drawn"
		label.position = Vector3(-0.05, 0.0, 0.0)
		label.rotation.y = -PI / 2.0
		label.pixel_size = 0.004
		label.font_size = 32
		label.modulate = Color(0.12, 0.08, 0.06)
		portrait.add_child(label)
	if label:
		label.text = ["", "o   o", "o   o\n\n~~", "o   o\n  ^\n ~~"][done]


func _on_signed(signed_name: String) -> void:
	finale_running = false
	Statue.eyes_on_canvas = false
	if drawing:
		drawing.queue_free()
		drawing = null
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	if signed_name == "Ann":
		_ending_seen()
	else:
		_ending_lifeless()


## Main ending: the statues stop, turn and lower their heads toward the portrait; the scraping stops; the
## front door opens to morning light; last shot on the memorial, with an eighth name in pencil.
func _ending_seen() -> void:
	ending = "seen"
	if _game_state:
		_game_state.set_flag(&"ending_seen")
		_game_state.say("You write her name. Ann.", 3.0)
	for s in get_tree().get_nodes_in_group(&"statue"):
		if s is Statue and s.visible:
			s.sleep()
			s._update_label()
			s.process_mode = Node.PROCESS_MODE_DISABLED
			var to: Vector3 = PORTRAIT_LOOK - s.global_position
			var tween := s.create_tween()
			tween.tween_property(s, "rotation:y", atan2(-to.x, -to.z), 1.5)
			tween.tween_property(s, "rotation:x", -0.25, 1.0)
	_morning_light()
	front_door.open()
	var memorial := get_node_or_null(^"Memorial") as Node3D
	if memorial:
		var pencil := Label3D.new()
		pencil.name = "EighthName"
		pencil.text = "Ann"
		pencil.font_size = 22
		pencil.pixel_size = 0.0022
		pencil.modulate = Color(0.25, 0.25, 0.27)
		pencil.position = Vector3(0, -0.29, 0.036)
		memorial.add_child(pencil)
		memorial.set("thought", "Eight names.")
	await get_tree().create_timer(4.0).timeout
	if not is_inside_tree():
		return
	# Final shot: the plaque.
	player.global_position = Vector3(3.5, 0, -2.9)
	var cam := player.get_camera()
	var d := Vector3(3.5, 1.65, -4.6) - cam.global_position
	player.rotation.y = atan2(-d.x, -d.z)
	player.get_node(^"Head").rotation.x = atan2(d.y, Vector2(d.x, d.z).length())
	await get_tree().create_timer(4.0).timeout
	if is_inside_tree():
		add_child(EndingSequence.new(true))


## Alternate ending: the door opens, but a new statue with Mai's face stands at the easel.
func _ending_lifeless() -> void:
	ending = "lifeless"
	if _game_state:
		_game_state.set_flag(&"ending_lifeless")
		_game_state.say("You sign your own name. Mai Santos.", 3.0)
	for s in get_tree().get_nodes_in_group(&"statue"):
		if s is Statue:
			s.sleep()
			s._update_label()
			s.process_mode = Node.PROCESS_MODE_DISABLED
	front_door.open()
	await get_tree().create_timer(3.0).timeout
	if not is_inside_tree():
		return
	# She steps back toward the door and looks back at the easel.
	player.global_position = Vector3(4.0, 0, -12.0)
	var statue: Node3D = load("res://scenes/statue.tscn").instantiate()
	statue.name = "MaiStatue"
	statue.set("start_awake", false)
	statue.set("show_debug_label", false)
	add_child(statue)
	statue.global_position = EASEL_SPOT
	statue.rotation.y = PI / 2.0 # Facing the canvas, pencil raised.
	statue.process_mode = Node.PROCESS_MODE_DISABLED
	var cam := player.get_camera()
	var d := EASEL_SPOT + Vector3(0, 1.5, 0) - cam.global_position
	player.rotation.y = atan2(-d.x, -d.z)
	player.get_node(^"Head").rotation.x = atan2(d.y, Vector2(d.x, d.z).length())
	if _game_state:
		_game_state.say("A new statue at the easel, holding a pencil. It has your face.", 4.0)
	await get_tree().create_timer(4.5).timeout
	if is_inside_tree():
		add_child(EndingSequence.new(false))


func _morning_light() -> void:
	var sun := DirectionalLight3D.new()
	sun.name = "MorningLight"
	sun.light_color = Color(1.0, 0.88, 0.7)
	sun.light_energy = 0.0
	sun.rotation = Vector3(-0.5, PI * 0.15, 0)
	add_child(sun)
	sun.create_tween().tween_property(sun, "light_energy", 1.4, 3.0)
	var env := get_node_or_null(^"WorldEnvironment") as WorldEnvironment
	if env and env.environment:
		var e := env.environment
		var tween := create_tween()
		tween.tween_property(e, "ambient_light_energy", maxf(e.ambient_light_energy, 1.2), 3.0)


## As she starts to draw, the old studio lamps stutter on: the whole room is a light zone, so a look up
## holds every model in view (not just the ones in the flashlight cone).
func _light_studio() -> void:
	if get_node_or_null(^"FinaleLight"):
		return
	var lamp := OmniLight3D.new()
	lamp.name = "FinaleLight"
	lamp.position = Vector3(7.7, 3.2, -12.0)
	lamp.omni_range = 9.0
	lamp.light_color = Color(1.0, 0.85, 0.65)
	lamp.light_energy = 1.3
	add_child(lamp)
	var zone := LightZone.new()
	zone.name = "FinaleLightZone"
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(11.6, 3.0, 10.0)
	shape.shape = box
	zone.add_child(shape)
	zone.position = Vector3(7.7, 1.5, -12.0)
	zone.light_path = NodePath("../FinaleLight")
	add_child(zone)


func _wake_finale_later() -> void:
	await get_tree().create_timer(FINALE_GRACE).timeout
	if not is_inside_tree() or not finale_running:
		return
	for s in _finale_statues():
		s.wake()
	if _game_state:
		_game_state.say("Plaster scrapes on the floorboards, all around you.", 3.0)
